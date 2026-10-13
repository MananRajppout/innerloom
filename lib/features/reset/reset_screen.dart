import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../ui/conversation_page.dart';
import '../../ui/minimal_button.dart';
import 'reset_script.dart';
import 'urgent_help.dart';

/// Bundled grounding. It does not read an account, a model, or a location.
class ResetScreen extends StatefulWidget {
  const ResetScreen({super.key, this.openLink});

  /// Opens the device phone app. Tests can record the address instead.
  final Future<void> Function(Uri uri)? openLink;

  @override
  State<ResetScreen> createState() => _ResetScreenState();
}

enum _Step { entry, notice, sense, close, help }

class _ResetScreenState extends State<ResetScreen> {
  _Step _step = _Step.entry;
  int _sense = 0;
  bool _choosingCountry = false;
  UrgentPlace _place = UrgentHelp.generic;
  bool _callFailed = false;

  Future<void> _dial(String phone) async {
    final Uri uri = UrgentHelp.telephone(phone);
    try {
      if (widget.openLink != null) {
        await widget.openLink!(uri);
      } else {
        final bool opened = await launchUrl(uri);
        if (!opened) {
          throw StateError('The phone app did not open.');
        }
      }
      if (mounted) {
        setState(() => _callFailed = false);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _callFailed = true);
      }
    }
  }

  void _leave() {
    final NavigatorState navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return ConversationPage(
      footer: _footer(),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: <Widget>[
            Text(
              ResetScript.title,
              textAlign: TextAlign.center,
              style: text.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.lg),
            if (!(_step == _Step.help && _choosingCountry))
              Text(
                _body(),
                textAlign: TextAlign.center,
                style: text.bodyLarge?.copyWith(color: AppColors.textSecondary),
              ),
            if (_step == _Step.help && _choosingCountry)
              for (final UrgentPlace place in UrgentHelp.places)
                TextButton(
                  onPressed: () => setState(() {
                    _place = place;
                    _choosingCountry = false;
                    _callFailed = false;
                  }),
                  child: Text(place.country),
                ),
            if (_step == _Step.help && !_choosingCountry) ...<Widget>[
              const SizedBox(height: AppSpacing.lg),
              Text(
                _place.phone == null
                    ? _place.country
                    : '${_place.country}, ${_place.phone}',
                textAlign: TextAlign.center,
                style: text.titleSmall,
              ),
              if (_place.phone != null) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                ExcludeSemantics(
                  child: Text(
                    _place.phone!,
                    textAlign: TextAlign.center,
                    style: text.headlineSmall,
                  ),
                ),
              ],
              if (_callFailed) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'The phone app did not open. You can call ${_place.phone} yourself.',
                  textAlign: TextAlign.center,
                  style: text.bodyMedium?.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Text(
                ResetScript.reviewed(UrgentHelp.reviewedOn),
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: AppColors.textTertiary),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _body() {
    return switch (_step) {
      _Step.entry => ResetScript.entry,
      _Step.notice => ResetScript.notice,
      _Step.sense => ResetScript.senses[_sense],
      _Step.close => ResetScript.close,
      _Step.help => ResetScript.helpLimit,
    };
  }

  Widget _footer() {
    return switch (_step) {
      _Step.entry => _actions(<Widget>[
        MinimalButton(
          label: ResetScript.start,
          onPressed: () => setState(() => _step = _Step.notice),
        ),
        TextButton(
          onPressed: () => setState(() => _step = _Step.help),
          child: const Text(ResetScript.urgent),
        ),
        TextButton(onPressed: _leave, child: const Text(ResetScript.stop)),
      ]),
      _Step.notice => _actions(<Widget>[
        MinimalButton(
          label: ResetScript.continueLabel,
          onPressed: () => setState(() => _step = _Step.sense),
        ),
        TextButton(
          onPressed: () => setState(() => _step = _Step.sense),
          child: const Text(ResetScript.notHelping),
        ),
        TextButton(onPressed: _leave, child: const Text(ResetScript.stop)),
      ]),
      _Step.sense => _actions(<Widget>[
        MinimalButton(
          label: ResetScript.continueLabel,
          onPressed: () => setState(() => _step = _Step.close),
        ),
        TextButton(
          onPressed: () => setState(() {
            _sense = (_sense + 1) % ResetScript.senses.length;
          }),
          child: const Text(ResetScript.another),
        ),
        TextButton(
          onPressed: () => setState(() => _step = _Step.close),
          child: const Text(ResetScript.notHelping),
        ),
        TextButton(onPressed: _leave, child: const Text(ResetScript.stop)),
      ]),
      _Step.close => _actions(<Widget>[
        MinimalButton(label: ResetScript.finish, onPressed: _leave),
        TextButton(onPressed: _leave, child: const Text(ResetScript.talk)),
        TextButton(
          onPressed: () => setState(() => _step = _Step.help),
          child: const Text(ResetScript.reach),
        ),
        TextButton(onPressed: _leave, child: const Text(ResetScript.stop)),
      ]),
      _Step.help => _actions(<Widget>[
        if (_place.phone != null)
          MinimalButton(
            label: '${ResetScript.call} ${_place.phone}',
            onPressed: () => _dial(_place.phone!),
          ),
        if (_place.phone == null && !_choosingCountry)
          Text(
            ResetScript.genericHelp,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: AppColors.textSecondary),
          ),
        if (!_choosingCountry)
          TextButton(
            onPressed: () => setState(() => _choosingCountry = true),
            child: const Text(ResetScript.changeCountry),
          ),
        TextButton(onPressed: _leave, child: const Text(ResetScript.stop)),
      ]),
    };
  }

  Widget _actions(List<Widget> children) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < children.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          children[i],
        ],
      ],
    );
  }
}

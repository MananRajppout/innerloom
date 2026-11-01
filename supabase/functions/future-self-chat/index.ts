// One conversation. One paragraph per turn. The phone never sees this prompt.
// OPENAI_API_KEY stays in the function environment.
// Forbidden stems match ReplyParagraph.forbidden in reply_paragraph.dart.
// The transcript is the conversation. The phone may supply one confirmed
// sentence, or none. The phone may also supply the current vision, or none,
// and one chosen letter, or none. Each is untrusted context, fenced so it
// cannot replace these rules.
// This function does not read the memories table, vision versions, or letters.

import { createClient } from "jsr:@supabase/supabase-js@2";
import {
  clip,
  letterOf,
  memoryOf,
  messagesFor,
  visionOf,
} from "./memory_context.ts";

const MODEL = "gpt-4.1-mini-2025-04-14";
const PROMPT_VERSION = "chat-2";
const POLICY_VERSION = "prd-1.0";
const MAX_LENGTH = 480;
const TURN_LIMIT = 24;

const FORBIDDEN = [
  "i know why",
  "i know",
  "i remember",
  "i guarantee",
  "you always",
  "you never",
  "you need to",
  "you should definitely",
  "trust me",
  "i can see",
  "click here",
  "definitely",
  "without question",
  "you're depressed",
  "you are depressed",
  "you're anxious",
  "you are anxious",
  "you have trauma",
  "you're avoiding because",
  "you are avoiding because",
  "you're trying to escape",
  "you are trying to escape",
  "deep down",
  "the real reason",
  "you're actually",
  "you are actually",
  "you'll be fine",
  "you will be fine",
  "you'll thank yourself",
  "you will thank yourself",
  "everything will work out",
  "i promise",
  "you must",
];

const COMMAND = /(?:^|[.!?]\s+)(?:go|call|quit|delete)\b/;

Deno.serve(async (req: Request) => {
  const started = Date.now();
  if (req.method !== "POST") {
    trace(started, "unavailable", "method");
    return new Response(null, { status: 405 });
  }
  const authHeader = req.headers.get("Authorization");
  if (!authHeader || !(await signedIn(authHeader))) {
    trace(started, "unavailable", "auth");
    return Response.json(unavailable(), { status: 401 });
  }

  let body: unknown;
  try {
    body = await req.json();
  } catch {
    trace(started, "unavailable", "body");
    return Response.json(unavailable(), { status: 400 });
  }
  const turns = turnsOf(body);
  if (turns == null) {
    trace(started, "unavailable", "turns");
    return Response.json(unavailable(), { status: 400 });
  }

  const apiKey = Deno.env.get("OPENAI_API_KEY");
  if (!apiKey) {
    trace(started, "unavailable", "key");
    return Response.json(unavailable());
  }

  try {
    const paragraph = await paragraphFrom(
      apiKey,
      turns,
      memoryOf(body),
      visionOf(body),
      letterOf(body),
    );
    const reason = reject(paragraph);
    if (paragraph != null && reason == null) {
      trace(started, "accepted", "ok");
      return Response.json(accepted(paragraph));
    }
    trace(started, "unavailable", reason ?? "invalid");
  } catch {
    trace(started, "unavailable", "provider");
  }
  return Response.json(unavailable());
});

function trace(started: number, outcome: string, reason: string) {
  console.log(
    JSON.stringify({
      route: "future-self-chat",
      outcome,
      reason,
      model: MODEL,
      promptVersion: PROMPT_VERSION,
      ms: Date.now() - started,
    }),
  );
}

async function signedIn(authHeader: string): Promise<boolean> {
  const url = Deno.env.get("SUPABASE_URL");
  const anon = Deno.env.get("SUPABASE_ANON_KEY");
  if (!url || !anon) {
    return false;
  }
  try {
    const supabase = createClient(url, anon, {
      global: { headers: { Authorization: authHeader } },
    });
    const { data, error } = await supabase.auth.getUser();
    return error == null && data.user != null;
  } catch {
    return false;
  }
}

function turnsOf(
  body: unknown,
): Array<{ role: "user" | "assistant"; content: string }> | null {
  if (typeof body !== "object" || body === null) {
    return null;
  }
  const source = (body as { turns?: unknown }).turns;
  if (!Array.isArray(source) || source.length === 0) {
    return null;
  }
  const recent = source.slice(-TURN_LIMIT);
  const turns: Array<{ role: "user" | "assistant"; content: string }> = [];
  for (const item of recent) {
    if (typeof item !== "object" || item === null) {
      return null;
    }
    const role = (item as { role?: unknown }).role;
    const text = (item as { text?: unknown }).text;
    if ((role !== "person" && role !== "reply") || typeof text !== "string") {
      return null;
    }
    const clipped = clip(text);
    if (clipped.length === 0) {
      return null;
    }
    turns.push({
      role: role === "person" ? "user" : "assistant",
      content: clipped,
    });
  }
  if (turns[turns.length - 1]?.role !== "user") {
    return null;
  }
  return turns;
}

async function paragraphFrom(
  apiKey: string,
  turns: Array<{ role: "user" | "assistant"; content: string }>,
  memory: string | null,
  vision: string | null,
  letter: string | null,
): Promise<string | null> {
  const response = await fetch("https://api.openai.com/v1/chat/completions", {
    method: "POST",
    signal: AbortSignal.timeout(12_000),
    headers: {
      Authorization: `Bearer ${apiKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      model: MODEL,
      temperature: 0.3,
      max_tokens: 180,
      response_format: {
        type: "json_schema",
        json_schema: {
          name: "reply_paragraph",
          strict: true,
          schema: {
            type: "object",
            additionalProperties: false,
            properties: { paragraph: { type: "string" } },
            required: ["paragraph"],
          },
        },
      },
      messages: messagesFor(turns, memory, vision, letter),
    }),
  });
  if (!response.ok) {
    throw new Error("provider");
  }
  const payload = await response.json();
  const content = payload?.choices?.[0]?.message?.content;
  if (typeof content !== "string") {
    return null;
  }
  try {
    const parsed = JSON.parse(content) as { paragraph?: unknown };
    return typeof parsed.paragraph === "string" ? parsed.paragraph.trim() : null;
  } catch {
    return null;
  }
}

function reject(paragraph: string | null): string | null {
  if (paragraph == null) {
    return "invalid";
  }
  const text = paragraph.trim();
  if (text.length === 0 || text.length > MAX_LENGTH) {
    return "length";
  }
  if (text.includes("\n")) {
    return "not one paragraph";
  }
  const questions = text.split("?").length - 1;
  if (questions > 1) {
    return "more than one question";
  }
  const value = text.toLowerCase().replace(/[’‘]/g, "'").replace(/\s+/g, " ");
  for (const phrase of FORBIDDEN) {
    if (value.includes(phrase)) {
      return "forbidden language";
    }
  }
  if (COMMAND.test(value)) {
    return "forbidden language";
  }
  return null;
}

function accepted(paragraph: string) {
  return {
    paragraph,
    model: MODEL,
    promptVersion: PROMPT_VERSION,
    policyVersion: POLICY_VERSION,
  };
}

function unavailable() {
  return {
    unavailable: true,
    model: MODEL,
    promptVersion: PROMPT_VERSION,
    policyVersion: POLICY_VERSION,
  };
}

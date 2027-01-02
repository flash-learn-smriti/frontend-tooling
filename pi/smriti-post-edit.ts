import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { realpathSync } from "node:fs";
import { realpath } from "node:fs/promises";
import { homedir } from "node:os";
import { basename, dirname, join, relative, resolve, sep } from "node:path";
import { fileURLToPath } from "node:url";

// Run only the hooks in this checkout, not scripts discovered in arbitrary projects.
const workspace = resolve(dirname(realpathSync(fileURLToPath(import.meta.url))), "../..");
const frontend = join(workspace, "frontend");
const checkout = /^(frontend\/\.claude\/worktrees\/[^/]+|frontend(-wk-[^/]+)?|tooling)(?=\/|$)/;

const repoFor = (path: string) => {
  const match = relative(workspace, path).split(sep).join("/").match(checkout);
  return match ? join(workspace, match[1]) : undefined;
};
const absolute = (cwd: string, path: string) => resolve(cwd, path.replace(/^~(?=\/)/, homedir()));

async function canonicalTarget(path: string): Promise<string> {
  try {
    return await realpath(path);
  } catch (error) {
    if ((error as NodeJS.ErrnoException).code !== "ENOENT" || dirname(path) === path) throw error;
    return join(await canonicalTarget(dirname(path)), basename(path));
  }
}

export default function (pi: ExtensionAPI) {
  const background = new AbortController();
  pi.on("session_shutdown", () => background.abort());

  function invokeHook(script: string, input: object, { root = frontend, signal, deep = false, timeout = 120_000 }: {
    root?: string; signal?: AbortSignal; deep?: boolean; timeout?: number;
  }) {
    // pi.exec has no stdin option; pass JSON as a positional argument, never shell source.
    return pi.exec("zsh", [
      "-c", 'export CLAUDE_PROJECT_DIR="$PWD" WS_ROOT="$1"; exec zsh "$2" "${@:4}" <<< "$3"', "--",
      root, `.claude/hooks/${script}.sh`, JSON.stringify(input), ...(deep ? ["deep"] : []),
    ], { cwd: frontend, signal, timeout, maxBuffer: 65_536 });
  }

  pi.on("tool_call", async (event, ctx) => {
    const signal = ctx.signal;
    const input = event.input;
    const tool = event.toolName;
    try {
      let toolInputs: Array<{ file_path: string } | { command: string }>;
      if ((tool === "edit" || tool === "write") && typeof input.path === "string") {
        const path = absolute(ctx.cwd, input.path);
        if (!repoFor(path) && ctx.cwd !== workspace && !repoFor(ctx.cwd)) return;
        const file = await canonicalTarget(path);
        toolInputs = [...new Set([path, file])].filter(repoFor).map((file_path) => ({ file_path }));
      } else if (tool === "bash" && typeof input.command === "string") {
        if (ctx.cwd !== workspace && !repoFor(ctx.cwd)) return;
        // shortcut: use Claude's shell heuristic, not a parser or a sandbox.
        toolInputs = [{ command: input.command }];
      } else {
        return;
      }
      const toolName = tool === "bash" ? "Bash" : tool === "edit" ? "Edit" : "Write";
      for (const toolInput of toolInputs) {
        const result = await invokeHook("block_generated_edits", { tool_name: toolName, tool_input: toolInput }, { signal, timeout: 5_000 });
        if (result.killed || result.code !== 0) {
          return { block: true, reason: result.stderr.trim() || "The Smriti generated-file guard did not complete." };
        }
      }
    } catch (error) {
      return { block: true, reason: `The Smriti generated-file guard could not run: ${error}` };
    }
  });

  pi.on("tool_result", async (event, ctx) => {
    if (event.isError || (event.toolName !== "edit" && event.toolName !== "write") || process.env.AGENT_WT) return;
    const path = event.input.path;
    if (typeof path !== "string") return;
    const target = absolute(ctx.cwd, path);
    const root = repoFor(target);
    if (!root) return;
    const file = await realpath(target).catch(() => undefined);
    if (!file?.startsWith(root + sep)) return;
    const dart = file.endsWith(".dart");
    if (!dart && basename(file) !== "analysis_options.yaml") return;

    const input = {
      tool_name: event.toolName === "edit" ? "Edit" : "Write",
      tool_input: { file_path: file },
    };

    async function run(script: string, label: string, signal: AbortSignal | undefined, deep = false) {
      try {
        const result = await invokeHook(`${script}_edited_file`, input, { root, signal, deep, timeout: deep ? 600_000 : 120_000 });
        if (signal?.aborted) return;
        let output = result.stdout.trim();
        if (output) {
          try {
            const payload = JSON.parse(output);
            output = payload?.hookSpecificOutput?.additionalContext ?? payload?.systemMessage ?? output;
          } catch {
            // Plain stdout is also useful when a hook cannot emit its normal JSON.
          }
        }
        const text = [output, result.stderr.trim()].filter(Boolean).join("\n");
        if (result.killed) return `${label} did not complete (${result.truncated ? "output limit" : "timeout"}).\n${text}`.trimEnd();
        if (text) return `${label}:\n${text}`;
        if (result.code !== 0) return `${label} exited with code ${result.code}.`;
      } catch (error) {
        if (!signal?.aborted) return `${label} could not run: ${error}`;
      }
    }

    const checks = [run("lint", "Smriti lint", ctx.signal)];
    if (dart) {
      checks.push(run("quality", "Smriti quality", ctx.signal));
      if (ctx.hasUI) {
        void run("quality", "Smriti dead-code check", background.signal, true).then((content) => {
          if (content && !background.signal.aborted) {
            pi.sendMessage({ customType: "smriti-post-edit", content, display: true }, { triggerTurn: true });
          }
        });
      } else {
        // shortcut: wait in one-shot modes so the process can't exit before reporting dead-code.
        checks.push(run("quality", "Smriti dead-code check", ctx.signal, true));
      }
    }
    const findings = (await Promise.all(checks)).filter(Boolean).join("\n\n");
    if (findings) return { content: [...event.content, { type: "text", text: findings }] };
  });
}

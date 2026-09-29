export const meta = {
  name: 'run-chain',
  description: 'Run one chain of a docs/specs/<topic> plan test-first: red, green, polish, check per step, then chain gate and a verified multi-lens review',
  whenToUse: 'After /plan-feature has written docs/specs/<topic>/chains/. Usage: /run-chain <topic> <chain number>',
  phases: [
    { title: 'Preflight', detail: 'plan-check, branch feat/<topic>, step states' },
    { title: 'Red', detail: 'test-writer writes failing tests + stubs; red gate; test commit' },
    { title: 'Green', detail: 'implementer makes them pass; disputes go to an arbiter; green gate' },
    { title: 'Polish', detail: 'format + dart fix; lint-fixer; test-invariant gate' },
    { title: 'Check', detail: 'step-checker vs Goal/Do/Dont; one fix round; impl commit' },
    { title: 'Chain gate', detail: 'just test, lint, format, coverage' },
    { title: 'Review', detail: 'correctness/conventions/tests lenses, skeptic per finding, fixer' },
    { title: 'Wrap up', detail: 'progress + review commit' },
  ],
}

// Every pass/fail decision below is made by agentctl (tool/agentctl), relayed by the
// `runner` agent. Models only write code, tests and findings.

const AGENTCTL = 'dart run tool/agentctl/bin/agentctl.dart'
const ATTEMPTS = 2

const { topic, chain } = parseArgs(args)
const chainTag = String(chain).padStart(2, '0')

const RUNNER = {
  type: 'object',
  properties: { exit_code: { type: 'integer' }, stdout: { type: 'string' } },
  required: ['exit_code', 'stdout'],
}
const WORK = {
  type: 'object',
  properties: {
    status: { type: 'string', enum: ['done', 'test_dispute', 'blocked'] },
    summary: { type: 'string' },
    files: { type: 'array', items: { type: 'string' } },
    notes: { type: 'string' },
    dispute: {
      type: 'object',
      properties: { file: { type: 'string' }, case: { type: 'string' }, claim: { type: 'string' } },
    },
  },
  required: ['status', 'summary'],
}
const FINDINGS = {
  type: 'object',
  properties: {
    findings: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          file: { type: 'string' },
          line: { type: 'integer' },
          severity: { type: 'string', enum: ['blocking', 'minor'] },
          claim: { type: 'string' },
          evidence: { type: 'string' },
          fix: { type: 'string' },
        },
        required: ['file', 'severity', 'claim', 'fix'],
      },
    },
  },
  required: ['findings'],
}
const VERDICT = {
  type: 'object',
  properties: { refuted: { type: 'boolean' }, reason: { type: 'string' } },
  required: ['refuted', 'reason'],
}
const RULING = {
  type: 'object',
  properties: {
    test_wrong: { type: 'boolean' },
    ruling: { type: 'string' },
    instructions: { type: 'string' },
  },
  required: ['test_wrong', 'ruling', 'instructions'],
}

class Halt extends Error {
  constructor(where, summary, extra) {
    super(summary)
    this.where = where
    this.extra = extra || {}
  }
}

function parseArgs(a) {
  if (a && typeof a === 'object' && a.topic) return { topic: String(a.topic), chain: Number(a.chain) }
  const parts = String(a || '').trim().split(/[\s,]+/)
  if (parts.length < 2 || !/^\d+$/.test(parts[1])) {
    throw new Error('usage: /run-chain <topic> <chain number>, e.g. /run-chain browse_page 03')
  }
  return { topic: parts[0], chain: Number(parts[1]) }
}

async function gate(command, phaseName) {
  const r = await agent(`Run exactly:\n${AGENTCTL} ${command}`, {
    agentType: 'runner',
    schema: RUNNER,
    phase: phaseName,
    label: `agentctl ${command.split(' ')[0]} ${command.split(' ').slice(2).join(' ')}`.trim(),
  })
  if (!r) throw new Halt(phaseName, `runner died on: ${command}`)
  const last = r.stdout.trim().split('\n').pop()
  try {
    const parsed = JSON.parse(last)
    if (typeof parsed.ok !== 'boolean') throw new Error('no ok field')
    return parsed
  } catch (e) {
    return { ok: false, summary: `unreadable gate output (${e.message}): ${r.stdout.slice(0, 400)}` }
  }
}

async function commit(target, kind, phaseName) {
  const g = await gate(`commit ${topic} ${target} ${kind}`, phaseName)
  if (!g.ok) throw new Halt(phaseName, `commit ${kind} failed: ${g.summary || g.error}`, { gate: g })
  log(`committed ${g.summary}`)
  return g
}

function feedback(g) {
  if (!g) return ''
  return `\n\nThe previous attempt failed this gate — fix exactly this:\n${JSON.stringify(g, null, 2)}` +
    (g.report ? `\nFull report: ${g.report}` : '')
}

function work(role, prompt, phaseName, id) {
  return agent(prompt, { agentType: role, schema: WORK, phase: phaseName, label: `${role} ${id}` })
}

const halted = (where, summary, extra) => new Halt(where, summary, extra)

// ---------------------------------------------------------------- preflight
phase('Preflight')
const pre = await gate(`preflight ${topic} ${chain}`, 'Preflight')
if (!pre.ok) {
  return { topic, chain: chainTag, status: 'not started', reason: pre.summary || pre.error, gate: pre }
}
const chainBase = pre.base
const report = { topic, chain: chainTag, branch: pre.branch, steps: [], review: null, status: 'running' }
log(pre.summary)

try {
  for (const s of pre.steps) {
    if (s.state === 'done') {
      log(`${s.id} already committed — skipping`)
      continue
    }
    const stepReport = { id: s.id, title: s.title, attempts: {}, dispute: null, check: [] }
    report.steps.push(stepReport)
    const ctx = `Topic: ${topic}. Step ${s.id} — ${s.title}. Step file: ${s.file} (tdd: ${s.tdd}` +
      `${s.last ? '; last step of the chain — must end green' : ''}).`
    const redTag = `[${topic} ${s.id} red]`
    const stepDiff = s.tdd === 'none'
      ? 'git diff HEAD'
      : `git diff $(git log -1 --format=%H --fixed-strings --grep='${redTag}')^`

    // ---------------------------------------------------------------- red
    let redGate = null
    if (s.tdd !== 'none' && s.state !== 'red_done') {
      let fb = null
      for (let i = 1; i <= ATTEMPTS; i++) {
        stepReport.attempts.red = i
        await work('test-writer', `${ctx}\nWrite this step's failing tests and stubs.${feedback(fb)}`, 'Red', s.id)
        redGate = await gate(`red ${topic} ${s.id}`, 'Red')
        if (redGate.ok) break
        fb = redGate
      }
      if (!redGate.ok) throw halted(`${s.id} red`, redGate.summary, { gate: redGate })
      await commit(s.id, 'red', 'Red')
    }

    // ---------------------------------------------------------------- green
    let greenGate = null
    let fb = null
    let disputeUsed = false
    for (let i = 1; i <= ATTEMPTS; i++) {
      stepReport.attempts.green = i
      let w = await work('implementer', `${ctx}\nImplement this step.${feedback(fb)}`, 'Green', s.id)
      if (w && w.status === 'test_dispute') {
        if (disputeUsed) throw halted(`${s.id} green`, `second test dispute: ${w.summary}`, { dispute: w.dispute })
        disputeUsed = true
        const ruling = await agent(
          `${ctx}\nThe implementer disputes a pre-written test.\nDispute: ${JSON.stringify(w.dispute || {})}\n` +
            `Implementer's summary: ${w.summary}\nRule on it.`,
          { agentType: 'arbiter', schema: RULING, phase: 'Green', label: `arbiter ${s.id}` },
        )
        if (!ruling) throw halted(`${s.id} green`, 'arbiter failed')
        stepReport.dispute = { claim: w.dispute, test_wrong: ruling.test_wrong, ruling: ruling.ruling }
        if (ruling.test_wrong) {
          await work('test-writer', `${ctx}\nAn arbiter ruled one of this step's tests wrong. Change only what the ruling says.\n` +
            `Ruling: ${ruling.ruling}\nInstructions: ${ruling.instructions}`, 'Green', s.id)
          await commit(s.id, 'red-fix', 'Green')
        }
        w = await work('implementer', `${ctx}\nContinue implementing this step. An arbiter ruled on your test dispute ` +
          `(test_wrong: ${ruling.test_wrong}).\nRuling: ${ruling.ruling}\nInstructions: ${ruling.instructions}`, 'Green', s.id)
        if (w && w.status === 'test_dispute') throw halted(`${s.id} green`, `dispute after ruling: ${w.summary}`)
      }
      if (w && w.status === 'blocked') throw halted(`${s.id} green`, `implementer blocked: ${w.summary}`, { notes: w.notes })
      greenGate = await gate(`green ${topic} ${s.id}`, 'Green')
      if (greenGate.ok) break
      fb = greenGate
    }
    if (!greenGate.ok) throw halted(`${s.id} green`, greenGate.summary, { gate: greenGate })

    // ---------------------------------------------------------------- polish + check
    const polishAndVerify = async () => {
      let g = await gate(`polish ${topic} ${s.id}`, 'Polish')
      for (let i = 1; i <= ATTEMPTS; i++) {
        stepReport.attempts.polish = i
        if (!g.ok) {
          // A failing test in the package is the implementer's; lint and invariants are the lint-fixer's.
          const testsOnly = (g.failing_tests || []).length > 0 && !(g.diagnostics || []).length && !(g.regressions || []).some(r => !/test\(s\) fail/.test(r))
          await work(testsOnly ? 'implementer' : 'lint-fixer',
            `${ctx}\n${testsOnly ? 'Tests in the step packages fail after your change.' : 'Clear these diagnostics.'}${feedback(g)}`,
            'Polish', s.id)
        }
        g = await gate(`polish ${topic} ${s.id} --verify`, 'Polish')
        if (g.ok) return g
      }
      throw halted(`${s.id} polish`, g.summary, { gate: g })
    }
    await polishAndVerify()

    const check = await agent(
      `${ctx}\nCheck this step. Its changes: \`${stepDiff}\`.` +
        (redGate && redGate.already_passing && redGate.already_passing.length
          ? `\nThe red gate reported these cases already passing before implementation: ${JSON.stringify(redGate.already_passing)}`
          : ''),
      { agentType: 'step-checker', schema: FINDINGS, phase: 'Check', label: `step-checker ${s.id}` },
    )
    const blocking = ((check && check.findings) || []).filter(f => f.severity === 'blocking')
    stepReport.check = (check && check.findings) || []
    if (blocking.length) {
      const inTests = blocking.filter(f => /\/test\/|_test\.dart$/.test(f.file))
      const inLib = blocking.filter(f => !inTests.includes(f))
      if (inTests.length) {
        await work('test-writer', `${ctx}\nThe step check found problems in this step's tests. Fix exactly these, keeping every planned case:\n${JSON.stringify(inTests, null, 2)}`, 'Check', s.id)
        await commit(s.id, 'red-fix', 'Check')
      }
      if (inLib.length || inTests.length) {
        await work('implementer', `${ctx}\nThe step check found these problems — fix exactly these` +
          `${inTests.length ? ' (tests were corrected too; make them pass)' : ''}:\n${JSON.stringify(inLib, null, 2)}`, 'Check', s.id)
      }
      const g = await gate(`green ${topic} ${s.id}`, 'Check')
      if (!g.ok) throw halted(`${s.id} check`, `green failed after check fixes: ${g.summary}`, { gate: g })
      await polishAndVerify()
    }

    const c = await commit(s.id, 'impl', 'Check')
    stepReport.commit = c.sha
  }

  // ---------------------------------------------------------------- chain gate
  phase('Chain gate')
  const chainGate = async (label) => {
    let g = await gate(`chain ${topic} ${chain}`, 'Chain gate')
    for (let i = 1; !g.ok && i <= ATTEMPTS; i++) {
      await work('fixer', `Topic: ${topic}, chain ${chainTag}. The chain gate is red${label}. Fix it.${feedback(g)}`, 'Chain gate', `chain ${chainTag}`)
      g = await gate(`chain ${topic} ${chain}`, 'Chain gate')
    }
    if (!g.ok) throw halted(`chain ${chainTag} gate`, g.summary, { gate: g })
    return g
  }
  await chainGate('')

  // ---------------------------------------------------------------- review
  phase('Review')
  const diffScope = `Chain ${chainTag} of ${topic}: step files in ${pre.chain_dir}; commits ${chainBase}..HEAD.`
  const LENSES = [
    { key: 'correctness', model: 'opus' },
    { key: 'conventions' },
    { key: 'tests' },
  ]
  // Barrier: findings are de-duplicated across lenses before verification.
  const lensResults = await parallel(LENSES.map(l => () =>
    agent(`${diffScope}\nReview through the **${l.key}** lens.`, {
      agentType: 'reviewer', schema: FINDINGS, phase: 'Review', label: `review: ${l.key}`,
      ...(l.model ? { model: l.model } : {}),
    }).then(r => ((r && r.findings) || []).map(f => ({ ...f, lens: l.key })))))
  // Same file:line from several lenses → one finding carrying every claim.
  const byLocation = new Map()
  for (const f of lensResults.filter(Boolean).flat()) {
    const key = `${f.file}:${f.line || 0}`
    const prev = byLocation.get(key)
    if (!prev) {
      byLocation.set(key, f)
    } else {
      prev.claim += ` | ${f.lens}: ${f.claim}`
      prev.fix += ` | ${f.fix}`
      if (f.severity === 'blocking') prev.severity = 'blocking'
    }
  }
  const findings = [...byLocation.values()]
  log(`${findings.length} review finding(s) to verify`)

  const verdicts = await parallel(findings.map((f, i) => () =>
    agent(`${diffScope}\nTry to refute this ${f.lens} finding:\n${JSON.stringify(f, null, 2)}`, {
      agentType: 'skeptic', schema: VERDICT, phase: 'Review', label: `skeptic ${i + 1}: ${f.file}`,
    })))
  const confirmed = findings.filter((f, i) => verdicts[i] && !verdicts[i].refuted)
  report.review = {
    found: findings.length,
    confirmed: confirmed.map(f => `${f.severity} ${f.lens} ${f.file}:${f.line || '?'} — ${f.claim}`),
    refuted: findings.filter((f, i) => !verdicts[i] || verdicts[i].refuted).map((f, i) => `${f.file}:${f.line || '?'} — ${f.claim}`),
  }

  if (confirmed.length) {
    const fix = await work('fixer', `${diffScope}\nApply these confirmed review findings:\n${JSON.stringify(confirmed, null, 2)}`, 'Review', `chain ${chainTag}`)
    report.review.fixer = fix && fix.summary
    await chainGate(' after review fixes')
  }

  // ---------------------------------------------------------------- wrap up
  phase('Wrap up')
  await gate(`progress ${topic} ${chain} done`, 'Wrap up')
  const rc = await commit(String(chain), 'review', 'Wrap up')
  report.review_commit = rc.sha
  report.status = 'done'
  return report
} catch (e) {
  if (!(e instanceof Halt)) throw e
  phase('Wrap up')
  await gate(`progress ${topic} ${chain} halted`, 'Wrap up')
  report.status = 'halted'
  report.halted = { where: e.where, reason: e.message, ...e.extra }
  report.next = 'Read the gate report under .agent/runs/' + topic + '/. The halted phase\'s work is uncommitted in the tree: finish it by hand and commit it with agentctl commit, or discard it. Then run /run-chain again — preflight needs a clean tree and resumes from the first unfinished step.'
  return report
}

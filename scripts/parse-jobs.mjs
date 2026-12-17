import fs from 'node:fs'
const [src, out] = process.argv.slice(2)
const jobs = [], bad = []
let job = null
fs.readFileSync(src, 'utf8').replace(/^\uFEFF/, '').split('\n').forEach((raw, i) => {
  const line = raw.trim()
  if (!line || line.startsWith('//')) return
  const name = line.match(/^-\s*(.+)$/)
  if (name) { job = { name: name[1], line: i + 1, f: {} }; jobs.push(job); return }
  const kv = line.match(/^([A-Za-z ]+?)\s*:\s*(.*)$/)
  if (job && kv) job.f[kv[1].toLowerCase()] = kv[2].trim()
  else bad.push('line ' + (i + 1) + ': ' + line)
})

const UNIT = { cent: 1, coin: 100, cash: 10000, bundle: 1000000 }
const CHANCE = { high: 70, moderate: 60, neutral: 50, pair: 40, low: 30, 'very low': 20, 'extremely low': 10 }
const KNOWN = ['job application fee', 'employment chance', 'required skill exp', 'required level', 'required age', 'task', 'salary']
const num = (s = '') => (/^\d+$/.test(s.replace(/,/g, '')) ? Number(s.replace(/,/g, '')) : null)
const money = (s = '') => {
  let total = 0
  const rest = s.toLowerCase().replace(/(\d[\d,]*)\s*(cent|coin|cash|bundle)s?/g, (m, n, u) => { total += num(n) * UNIT[u]; return '' })
  return s && !rest.replace(/and|[,&\s]/g, '') ? total : null
}
const period = (s) => {
  let total = 0
  const rest = s.toLowerCase().replace(/(\d+)\s*(hour|minute)s?/g, (m, n, u) => { total += Number(n) * (u === 'hour' ? 60 : 1); return '' })
  return total && !rest.replace(/and|[,&\s]/g, '') ? total : null
}

const rows = jobs.map((j, i) => {
  const f = j.f
  const age = (f['required age'] || '').match(/^(?:(0)|(\d+) days? old)$/i)
  const task = (f.task || '').match(/^([\d,]+)\s*clicks?\s*per\s*(.+)$/i)
  const v = {
    fee: money(f['job application fee']),
    chance: CHANCE[(f['employment chance'] || '').toLowerCase()] ?? null,
    skill: num(f['required skill exp']),
    level: num(f['required level']),
    age: age ? Number(age[1] || age[2]) : null,
    clicks: task ? num(task[1]) : null,
    minutes: task ? period(task[2]) : null,
    salary: money(f.salary)
  }
  const wrong = Object.keys(v).filter((k) => v[k] === null)
  const extra = Object.keys(f).filter((k) => !KNOWN.includes(k))
  if (wrong.length || extra.length) bad.push('line ' + j.line + ' ' + j.name + ': check ' + wrong.concat(extra).join(', '))
  return '(' + [i + 1, "'" + j.name.replace(/'/g, "''") + "'", v.fee, v.chance, v.skill, v.level, v.age, v.clicks, v.minutes, v.salary].join(',') + ')'
})

console.log('Jobs found: ' + jobs.length)
if (bad.length || !jobs.length) {
  console.log('Problems: ' + bad.length + '\n' + bad.slice(0, 15).join('\n'))
  process.exit(1)
}

const cols = 'id,name,fee_cents,chance_pct,req_skill_exp,req_level,req_age_days,task_clicks,task_minutes,salary_cents'
fs.writeFileSync(out, `-- LifeSim Tycoon, Phase 5 job list. Safe to re-run.
create table if not exists public.jobs (
  id int primary key,
  name text not null,
  fee_cents bigint not null check (fee_cents >= 0),
  chance_pct int not null check (chance_pct between 1 and 100),
  req_skill_exp bigint not null,
  req_level int not null,
  req_age_days int not null,
  task_clicks int not null check (task_clicks > 0),
  task_minutes int not null check (task_minutes > 0),
  salary_cents bigint not null check (salary_cents >= 0)
);
alter table public.jobs enable row level security;
revoke all on public.jobs from anon, authenticated;
insert into public.jobs (${cols}) values
${rows.join(',\n')}
on conflict (id) do update set
${cols.split(',').slice(1).map((c) => c + ' = excluded.' + c).join(', ')};
`)

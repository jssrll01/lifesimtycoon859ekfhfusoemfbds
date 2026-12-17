import fs from 'node:fs'
const [src, outDir] = process.argv.slice(2)
const countries = [], regions = [], cities = [], bad = []
let c = null, r = null

fs.readFileSync(src, 'utf8').replace(/^\uFEFF/, '').split('\n').forEach((raw, i) => {
  const line = raw.replace(/\r$/, '')
  if (!line.trim()) return
  const text = line.trim()
  const ind = line.length - line.trimStart().length
  if (text.length > 80) { bad.push('line ' + (i + 1) + ': name too long'); return }
  if (ind === 0) {
    const m = text.match(/^-\s+(.+)$/)
    if (!m) { bad.push('line ' + (i + 1) + ': ' + text); return }
    c = { id: countries.length + 1, name: m[1] }
    countries.push(c)
    r = null
  } else if (ind === 3 && c) {
    r = { id: regions.length + 1, country: c.id, name: text }
    regions.push(r)
  } else if (ind === 6 && r) {
    cities.push({ id: cities.length + 1, region: r.id, name: text })
  } else {
    bad.push('line ' + (i + 1) + ': ' + text)
  }
})

countries.forEach((x) => { if (!regions.some((y) => y.country === x.id)) bad.push('country without regions: ' + x.name) })
regions.forEach((x) => { if (!cities.some((y) => y.region === x.id)) bad.push('region without cities: ' + x.name) })

console.log('Countries: ' + countries.length + ' | Regions: ' + regions.length + ' | Cities: ' + cities.length)
if (bad.length || !cities.length) {
  console.log('Problems: ' + bad.length + '\n' + bad.slice(0, 15).join('\n'))
  process.exit(1)
}

const q = (s) => "'" + s.replace(/'/g, "''") + "'"
fs.mkdirSync(outDir, { recursive: true })
const files = []
const put = (body) => {
  const n = String(files.length).padStart(2, '0')
  const f = outDir + '/map_' + n + '.sql'
  fs.writeFileSync(f, '-- LifeSim Tycoon, Phase 7 map seed part ' + n + '. Safe to re-run.\n' + body)
  files.push(f)
}

put(
  'insert into public.map_countries (id, name) values\n' +
  countries.map((x) => '(' + x.id + ',' + q(x.name) + ')').join(',\n') +
  '\non conflict (id) do update set name = excluded.name;\n\n' +
  'insert into public.map_regions (id, country_id, name) values\n' +
  regions.map((x) => '(' + x.id + ',' + x.country + ',' + q(x.name) + ')').join(',\n') +
  '\non conflict (id) do update set country_id = excluded.country_id, name = excluded.name;\n'
)

const CHUNK = 2000
for (let i = 0; i < cities.length; i += CHUNK) {
  put(
    'insert into public.map_cities (id, region_id, name) values\n' +
    cities.slice(i, i + CHUNK).map((x) => '(' + x.id + ',' + x.region + ',' + q(x.name) + ')').join(',\n') +
    '\non conflict (id) do update set region_id = excluded.region_id, name = excluded.name;\n'
  )
}
console.log('Seed files written: ' + files.length)

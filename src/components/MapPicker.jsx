import { useCallback, useEffect, useState } from 'react'
import { useLoad } from '../hooks/useLoad.js'
import { loadCountries, loadRegions, loadCities } from '../lib/map.js'
import { MAP_PAGE_SIZE } from '../config/map.js'

function Status({ loading, error, retry }) {
  if (error) {
    return (
      <>
        <p className="sch-msg" role="status">{error}</p>
        <button type="button" className="sch-btn" onClick={retry}>Try again</button>
      </>
    )
  }
  return loading ? <p className="sch-next" role="status">Loading map...</p> : null
}

function Places({ items, note, onPick }) {
  if (!items.length) return <p className="sch-next">Nothing here yet.</p>
  return (
    <div className="map-grid">
      {items.map((p) => (
        <button type="button" className="sch-btn map-place" key={p.id} onClick={() => onPick(p)}>
          <strong>{p.name}</strong>
          {note && <small>{note(p)}</small>}
        </button>
      ))}
    </div>
  )
}

export function Countries({ onPick }) {
  const { data, error, reload } = useLoad(loadCountries)
  return (
    <>
      <Status loading={!data} error={error} retry={reload} />
      {data && <Places items={data} note={(c) => c.regions + ' regions'} onPick={onPick} />}
    </>
  )
}

export function Regions({ countryId, onPick }) {
  const { data, error, reload } = useLoad(loadRegions, countryId)
  return (
    <>
      <Status loading={!data} error={error} retry={reload} />
      {data && <Places items={data.regions} note={(r) => r.cities + ' cities'} onPick={onPick} />}
    </>
  )
}

export function Cities({ regionId, onPick }) {
  const [list, setList] = useState(null)
  const [more, setMore] = useState(false)
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)

  const load = useCallback(async (after) => {
    setBusy(true)
    setError('')
    try {
      const d = await loadCities(regionId, after)
      setList((old) => (after ? [...(old || []), ...d.cities] : d.cities))
      setMore(d.cities.length === MAP_PAGE_SIZE)
    } catch (e) {
      setError(e.message)
    }
    setBusy(false)
  }, [regionId])

  useEffect(() => { load(0) }, [load])

  const after = list && list.length ? list[list.length - 1].id : 0

  return (
    <>
      <Status loading={!list} error={error} retry={() => load(after)} />
      {list && <Places items={list} onPick={onPick} />}
      {more && <button type="button" className="sch-btn" disabled={busy} onClick={() => load(after)}>Load more</button>}
    </>
  )
}

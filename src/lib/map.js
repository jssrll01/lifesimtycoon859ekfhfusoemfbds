import { rpc } from './api.js'

async function call(name, args) {
  const { data, error } = await rpc(name, args)
  if (error) throw new Error('Could not load the map. Try again.')
  return data
}

export const loadCountries = () => call('map_list_countries')
export const loadRegions = (countryId) => call('map_list_regions', { p_country: countryId })
export const loadCities = (regionId, after = 0) => call('map_list_cities', { p_region: regionId, p_after: after })

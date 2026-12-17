export const CENTS_PER_COIN = 100
export const COINS_PER_CASH = 100
export const CASH_PER_BUNDLE = 100

export const START = { balanceCents: 100, level: 0, exp: 0, ageDays: 0, inventory: [] }

export const LEVEL_FIRST_EXP = 100
export const LEVEL_GROWTH = 1.1
export const LEVEL_CAP = 500

export const HEALTH_MAX = 1000
export const DEATH_WAIT_DAYS = 90
export const MAX_ACTIVE_APPLICATIONS = 3
export const HIRE_DRAW_MS = 60 * 60 * 1000
export const WORK_CYCLE_MS = 3 * 60 * 60 * 1000
export const TIMEZONE = 'Asia/Manila'

export const EMPLOYMENT_CHANCE = {
  'High': 0.7,
  'Moderate': 0.6,
  'Neutral': 0.5,
  'Pair': 0.4,
  'Low': 0.3,
  'Very Low': 0.2,
  'Extremely Low': 0.1
}

export const SCHOOL_STAGES = [
  { id: 'basics', name: 'Basics', requiredExp: 0, clicksPerExp: [3, 1], maxExpPerDay: 100 },
  { id: 'highschool', name: 'High School', requiredExp: 300, clicksPerExp: [5, 2], maxExpPerDay: 120 },
  { id: 'college', name: 'College', requiredExp: 1000, clicksPerExp: [8, 4], maxExpPerDay: 148 },
  { id: 'masters', name: 'Masters', requiredExp: 3000, clicksPerExp: [10, 6], maxExpPerDay: 180 }
]
export const SCHOOL_DAILY_CLICKS = 300

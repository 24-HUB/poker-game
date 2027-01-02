export const playtestAliases = Object.freeze(['E', 'F']);

export function isPlaytestPair(rows) {
  return Array.isArray(rows) && rows.length === playtestAliases.length
    && playtestAliases.every((alias) => rows.some((row) => row?.alias === alias));
}

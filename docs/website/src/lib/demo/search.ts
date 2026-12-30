// The ranking of src/emoji/search.odin, without the plurals, typos and aliases that no scene uses.
import { emoji } from '../emoji/sprite';

export type Usage = Readonly<Record<number, number>>;

/** Returns 3 for a whole word, 2 for a word prefix, 1 for a substring, 0 for no match. */
function matchScore(haystack: string, needle: string): number {
	let best = 0;
	for (let at = haystack.indexOf(needle); at >= 0; at = haystack.indexOf(needle, at + 1)) {
		const startsWord = at === 0 || !/[a-z0-9]/.test(haystack[at - 1]);
		const endsWord = !/[a-z0-9]/.test(haystack[at + needle.length] ?? '');
		if (startsWord && endsWord) return 3;
		best = Math.max(best, startsWord ? 2 : 1);
	}
	return best;
}

/** Ranks base emoji matching every query token by score, then usage, then table order. */
export function search(query: string, usage: Usage): number[] {
	const tokens = query.toLowerCase().split(/\s+/).filter(Boolean);
	if (!tokens.length) return [];
	const hits: { id: number; score: number }[] = [];
	for (const record of emoji) {
		if (record.base !== record.id) continue;
		const scores = tokens.map((token) => Math.max(matchScore(record.name, token), matchScore(record.keywords, token)));
		if (scores.every(Boolean)) hits.push({ id: record.id, score: scores.reduce((sum, s) => sum + s, 0) });
	}
	hits.sort((a, b) => b.score - a.score || (usage[b.id] ?? 0) - (usage[a.id] ?? 0) || a.id - b.id);
	return hits.map((hit) => hit.id);
}

/** Lists a group: 0 is Recent, cut to one screen of `limit` emoji, and the rest are Unicode groups. */
export function listGroup(group: number, usage: Usage, limit: number): number[] {
	if (group === 0) {
		return Object.keys(usage)
			.map(Number)
			.sort((a, b) => usage[b] - usage[a] || a - b)
			.slice(0, limit);
	}
	return emoji.filter((record) => record.base === record.id && record.group === group - 1).map((record) => record.id);
}

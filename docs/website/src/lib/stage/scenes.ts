// The demo's script as data: what each scene types into the message field and which keys it presses.
import { idOf } from '../emoji/sprite';
import type { KeyInput } from '../demo/picker.svelte';
import type { Usage } from '../demo/search';

export type Step =
	| { kind: 'open' }
	| { kind: 'type'; text: string }
	| { kind: 'key'; input: KeyInput; caps: string[]; label: string; quick?: boolean };

export interface Scene {
	message: string;
	steps: Step[];
}

const open: Step = { kind: 'open' };
const type = (text: string): Step => ({ kind: 'type', text });
const insert: Step = { kind: 'key', input: { key: 'Enter' }, caps: ['Enter'], label: 'Insert' };
const stage: Step = { kind: 'key', input: { key: 'Enter', ctrl: true }, caps: ['Ctrl', 'Enter'], label: 'Add to pack' };
const tone: Step = { kind: 'key', input: { key: 'ArrowRight' }, caps: ['→'], label: 'Choose a tone' };

export const scenes: Scene[] = [
	{ message: 'Friday, finally ', steps: [open, type('party'), insert] },
	{
		message: 'Cake at four ',
		steps: [
			open,
			type('cake'),
			stage,
			{ kind: 'key', input: { key: 'Escape' }, caps: ['Esc'], label: 'Clear search' },
			stage,
			insert
		]
	},
	{
		message: 'Sounds good ',
		steps: [
			open,
			type('thumbs'),
			{ kind: 'key', input: { key: 'Enter', shift: true }, caps: ['Shift', 'Enter'], label: 'Skin tones' },
			tone,
			{ ...tone, quick: true },
			{ ...tone, quick: true },
			insert
		]
	}
];

// Most used first. It fills the Frequent tab and puts 🎉 ahead of the other "party" matches.
const frequent = [
	...'🎉 😂 👍 🚀 🔥 🙏 🥳 😍 ✨ 👏 🤔 😭 🙌 💯 👀 😊 🎂 🤣 💪 😎 👋 ✅ 🌈 ☕'.split(' '),
	...'🍕 😅 🤝 💀 🥰 🎁 ⭐ 🌴 🐝 🎈 😴 🤯 🍺 💡 📌 🏆 🌊 🐧 🦊 🎵 ⚡ 🍀 😉 🤩'.split(' ')
];

export const seedUsage = (): Usage =>
	Object.fromEntries(frequent.map((char, rank) => [idOf(char), frequent.length - rank]));

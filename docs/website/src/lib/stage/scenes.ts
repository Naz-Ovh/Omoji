// The demo's script as data: what each scene types into the message field and which keys it presses.
import { idOf } from '../emoji/sprite';
import type { KeyInput, Theme } from '../demo/picker.svelte';
import type { Usage } from '../demo/search';

export type Step =
	| { kind: 'open' }
	| { kind: 'type'; text: string }
	| { kind: 'key'; input: KeyInput; caps: string[]; label: string; quick?: boolean };

export interface Scene {
	message: string;
	theme: Theme;
	steps: Step[];
}

const open: Step = { kind: 'open' };
const type = (text: string): Step => ({ kind: 'type', text });
const insert: Step = { kind: 'key', input: { key: 'Enter' }, caps: ['Enter'], label: 'Insert' };
const stage: Step = { kind: 'key', input: { key: 'Enter', ctrl: true }, caps: ['Ctrl', 'Enter'], label: 'Collect' };
const tone: Step = { kind: 'key', input: { key: 'ArrowRight' }, caps: ['→'], label: 'Change the tone' };

export const scenes: Scene[] = [
	{ message: 'Friday, finally ', theme: 'graphite', steps: [open, type('party'), insert] },
	{
		message: 'Cake at four ',
		theme: 'porcelain',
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
		theme: 'graphite',
		steps: [
			open,
			type('hand'),
			{ kind: 'key', input: { key: 'Enter', shift: true }, caps: ['Shift', 'Enter'], label: 'Skin tone' },
			tone,
			{ ...tone, quick: true },
			{ ...tone, quick: true },
			insert
		]
	}
];

// Most used first. It fills Recent, which shows one screen of 54, and puts 🎉 ahead of the other "party" matches.
const frequent = [
	...'🎉 😂 👍 🚀 🔥 🙏 🥳 😍 ✨ 👏 🤔 😭 🙌 💯 👀 😊 🎂 🤣 💪 😎 👋 ✅ 🌈 ☕'.split(' '),
	...'🍕 😅 🤝 💀 🥰 🎁 ⭐ 🌴 🐝 🎈 😴 🤯 🍺 💡 📌 🏆 🌊 🐧 🦊 🎵 ⚡ 🍀 😉 🤩 ❤️ 👌 🙂 💜 🎯 🎶'.split(' ')
];

export const seedUsage = (): Usage =>
	Object.fromEntries(frequent.map((char, rank) => [idOf(char), frequent.length - rank]));

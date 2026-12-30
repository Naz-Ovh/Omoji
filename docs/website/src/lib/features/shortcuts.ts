// The keyboard drawing as data: a compact 15-unit layout, and the shortcuts it lights up.

export interface Key {
	id: string;
	label: string;
	/** Width in key units. */
	units: number;
}

export interface Shortcut {
	keys: string[];
	name: string;
	action: string;
}

const key = (id: string, units = 1, label = id): Key => ({ id, label, units });
const letters = (text: string): Key[] => [...text].map((char) => key(char));

export const rows: Key[][] = [
	[key('Esc'), ...letters('1234567890-='), key('Backspace', 2)],
	[key('Tab', 1.5), ...letters('QWERTYUIOP[]'), key('\\', 1.5)],
	[key('Caps', 1.75), ...letters("ASDFGHJKL;'"), key('Enter', 2.25)],
	[key('Shift', 2.25), ...letters('ZXCVBNM,.'), key('RightShift', 1.75, 'Shift'), key('Up', 1, '↑'), key('/')],
	[
		key('Ctrl', 1.25),
		key('Super', 1.25),
		key('Alt', 1.25),
		key('Space', 6.25, ''),
		key('RightAlt', 1, 'Alt'),
		key('RightCtrl', 1, 'Ctrl'),
		key('Left', 1, '←'),
		key('Down', 1, '↓'),
		key('Right', 1, '→')
	]
];

export const shortcuts: Shortcut[] = [
	{ keys: ['Super', 'E'], name: 'Open', action: 'Open the picker. Press it again to close.' },
	{ keys: ['Left', 'Up', 'Down', 'Right'], name: 'Move', action: 'Move through the grid.' },
	{ keys: ['Tab'], name: 'Category', action: 'Next category. Add Shift to go back.' },
	{ keys: ['Shift', 'Enter'], name: 'Skin tone', action: 'Change the skin tone of every emoji at once.' },
	{ keys: ['Ctrl', 'Enter'], name: 'Collect', action: 'Collect up to 16 emoji, then insert them together.' },
	{ keys: ['Backspace'], name: 'Undo', action: 'Drop the last one you collected.' },
	{ keys: ['Enter'], name: 'Insert', action: 'Insert it, and copy it to the clipboard.' },
	{ keys: ['Esc'], name: 'Close', action: 'Clear the search, then the collection, then close.' }
];

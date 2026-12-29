<script lang="ts">
	import { emoji } from '../emoji/sprite';
	import Emoji from '../components/Emoji.svelte';
	import type { Outcome, Picker } from './picker.svelte';

	let { picker, onoutcome }: { picker: Picker; onoutcome: (outcome: Outcome) => void } = $props();

	// Places the strip above its cell, or below when there is no room, inside the picker.
	function place(popup: HTMLElement) {
		const cell = document.getElementById(`demo-cell-${picker.tones?.anchor}`);
		const root = popup.offsetParent;
		if (!cell || !root) return;
		const at = cell.getBoundingClientRect();
		const box = root.getBoundingClientRect();
		const x = at.left - box.left + (at.width - popup.offsetWidth) / 2;
		const above = at.top - box.top - popup.offsetHeight - 2;
		popup.style.left = `${Math.max(2, Math.min(x, box.width - popup.offsetWidth - 4))}px`;
		popup.style.top = `${above < 0 ? at.bottom - box.top + 2 : above}px`;
	}
</script>

{#if picker.tones}
	<div class="tones" data-tones role="listbox" aria-label="Skin tone" {@attach place}>
		{#each picker.tones.ids as id, variant (id)}
			<button
				type="button"
				role="option"
				tabindex="-1"
				aria-label={emoji[id].name}
				aria-selected={picker.tones.selected === variant}
				onclick={(event) => onoutcome(picker.pickTone(variant, event.ctrlKey || event.metaKey))}
				oncontextmenu={(event) => {
					event.preventDefault();
					onoutcome(picker.pickTone(variant, true));
				}}
			>
				<Emoji {id} decorative />
			</button>
		{/each}
	</div>
	<span class="visually-hidden" role="status">{emoji[picker.tones.ids[picker.tones.selected]].name}</span>
{/if}

<style>
	.tones {
		position: absolute;
		display: flex;
		width: min(262px, 100% - 6px);
		padding: 4px;
		border: 1px solid var(--border);
		border-radius: 8px;
		background: var(--surface);
		box-shadow: 0 10px 24px -6px rgb(0 0 0 / 0.6);
	}

	button {
		display: grid;
		flex: 1;
		place-items: center;
		height: 42px;
		padding: 0;
		border: 1px solid transparent;
		border-radius: 8px;
		background: none;
	}

	button[aria-selected='true'] {
		border-color: var(--accent);
		background: var(--selected);
	}
</style>

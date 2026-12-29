<script lang="ts">
	import { idOf, tabNames } from '../emoji/sprite';
	import Emoji from '../components/Emoji.svelte';
	import type { Picker } from './picker.svelte';

	let { picker }: { picker: Picker } = $props();

	const icons = ['🕒', '😀', '👋', '🐻', '🍔', '✈️', '⚽', '💡', '❤️', '🏁'].map(idOf);
</script>

<div class="tabs" role="tablist" aria-label="Emoji categories">
	{#each tabNames as name, tab (name)}
		<button
			type="button"
			role="tab"
			tabindex="-1"
			title={name}
			aria-label={name}
			aria-selected={picker.tab === tab}
			aria-controls="demo-grid"
			onclick={() => picker.setTab(tab)}
		>
			<Emoji id={icons[tab]} size={15} decorative />
		</button>
	{/each}
</div>

<style>
	.tabs {
		display: grid;
		grid-template-columns: repeat(10, 1fr);
		height: 30px;
		margin: 0 10px 8px;
	}

	button {
		display: grid;
		place-items: center;
		padding: 0;
		border: 0;
		border-radius: 7px;
		background: none;
	}

	button:hover {
		background: var(--hover);
	}

	button[aria-selected='true'] {
		background:
			linear-gradient(var(--accent), var(--accent)) bottom / calc(100% - 14px) 2px no-repeat,
			var(--selected);
	}
</style>

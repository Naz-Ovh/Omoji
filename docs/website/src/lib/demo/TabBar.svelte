<script lang="ts">
	import { idOf, tabNames } from '../emoji/sprite';
	import Emoji from '../components/Emoji.svelte';
	import type { Picker } from './picker.svelte';

	let { picker }: { picker: Picker } = $props();

	const icons = ['🕒', '😀', '👋', '🐻', '🍔', '✈️', '⚽', '💡', '❤️', '🏁'].map(idOf);
</script>

<div class="tabs">
	{#each tabNames as name, tab (name)}
		<span class={{ active: picker.tab === tab }}>
			<Emoji id={icons[tab]} size={15} />
		</span>
	{/each}
</div>

<style>
	.tabs {
		display: grid;
		grid-template-columns: repeat(10, 1fr);
		height: 30px;
		margin: 0 10px 8px;
	}

	span {
		display: grid;
		place-items: center;
		border-radius: var(--r-s);
	}

	.active {
		position: relative;
		background: var(--selected);
	}

	.active::after {
		content: '';
		position: absolute;
		inset: auto 7px 0;
		height: 2px;
		background: var(--accent);
	}
</style>

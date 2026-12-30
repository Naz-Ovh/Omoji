<script lang="ts">
	import type { Picker } from './picker.svelte';
	import Rail from './Rail.svelte';
	import SearchBar from './SearchBar.svelte';
	import Grid from './Grid.svelte';
	import Tray from './Tray.svelte';

	let { picker }: { picker: Picker } = $props();
</script>

<div class={['picker', picker.theme]}>
	<div class="piece rail"><Rail {picker} /></div>
	<div class="piece search"><SearchBar {picker} /></div>
	<div class="piece panel"><Grid {picker} /></div>
	{#if picker.tray.length}
		<div class="piece tray"><Tray {picker} /></div>
	{/if}
</div>

<style>
	/* The app's metrics: separate pieces, and a tray whose height stays reserved so nothing ever moves. */
	.picker {
		display: grid;
		grid-template-columns: 56px auto;
		grid-template-rows: 56px 320px 52px;
		justify-content: start;
		gap: 10px;
		color: var(--text);
		line-height: 1.3;
		text-align: left;
	}

	/* Colours of the app's themes, from src/ui/theme.odin. */
	.graphite {
		--surface-top: #2a2a2e;
		--surface-bottom: #19191c;
		--text: #f5f4f1;
		--muted-text: #aaa9a9;
		--accent: #ffc83d;
		--on-accent: #1a1714;
		--selected: linear-gradient(#555558, #424246);
		--selected-edge: inset 0 1px rgb(255 255 255 / 0.19);
		--edge: rgb(255 255 255 / 0.07);
		--near: 0 2px 4px rgb(0 0 0 / 0.2);
		--far: 0 12px 28px -4px rgb(0 0 0 / 0.4);
	}

	.porcelain {
		--surface-top: #fff;
		--surface-bottom: #f8f7f9;
		--text: #1c1b20;
		--muted-text: #605f63;
		--accent: #f04a2a;
		--on-accent: #fff;
		--selected: linear-gradient(#ffe3dc, #ffe3dc);
		--selected-edge: none;
		--edge: rgb(28 27 32 / 0.08);
		--near: 0 2px 5px rgb(28 27 32 / 0.08);
		--far: 0 12px 28px -4px rgb(28 27 32 / 0.22);
	}

	/* Every piece shows its own part of one gradient that runs down the whole popup. */
	.piece {
		display: flex;
		align-items: center;
		min-width: 0;
		border-radius: 8px;
		background: linear-gradient(var(--surface-top), var(--surface-bottom)) 0 calc(var(--y) * -1) / 100% 448px;
		box-shadow:
			inset 0 0 0 1px var(--edge),
			var(--near),
			var(--far);
	}

	.rail {
		--y: 0px;
		grid-row: 1 / 3;
		flex-direction: column;
		justify-content: space-between;
		padding-block: 10px;
	}

	.search {
		--y: 0px;
		gap: 12px;
		width: calc(var(--columns) * 48px + 32px);
		padding: 0 22px 0 20px;
	}

	.panel {
		--y: 66px;
		padding: 16px;
	}

	.panel > :global(*) {
		flex: 1;
	}

	.tray {
		--y: 396px;
		grid-column: 2;
		justify-self: start;
		padding-inline: 10px;
	}
</style>

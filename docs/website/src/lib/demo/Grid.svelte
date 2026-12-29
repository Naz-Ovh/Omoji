<script lang="ts">
	import Emoji from '../components/Emoji.svelte';
	import { COLUMNS, ROWS, type Picker } from './picker.svelte';

	let { picker }: { picker: Picker } = $props();

	// The demo never moves the selection below the first page, so the grid does not scroll.
	let visible = $derived(picker.results.slice(0, COLUMNS * ROWS));
</script>

<div class="grid">
	{#each visible as id, index (id)}
		<span class={{ selected: picker.selected === index }}>
			<Emoji {id} />
		</span>
	{/each}
</div>

<style>
	.grid {
		display: grid;
		grid-template-columns: repeat(8, 1fr);
		grid-auto-rows: 42px;
		align-content: start;
		height: 210px;
		margin: 0 10px 8px;
		overflow: hidden;
	}

	span {
		display: grid;
		place-items: center;
		border: 1px solid transparent;
		border-radius: var(--r-s);
	}

	.selected {
		border-color: var(--accent);
		background: var(--selected);
	}
</style>

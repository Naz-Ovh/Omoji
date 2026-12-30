<script lang="ts">
	import Emoji from '../components/Emoji.svelte';
	import { withTone } from '../emoji/sprite';
	import { COLUMNS, ROWS, type Picker } from './picker.svelte';

	let { picker }: { picker: Picker } = $props();

	// The demo never moves the selection below the first page, so the grid does not scroll.
	let visible = $derived(picker.results.slice(0, COLUMNS * ROWS));
</script>

{#if visible.length}
	<div class="grid">
		{#each visible as id, index (id)}
			<span class={{ selected: picker.selected === index }}>
				<Emoji id={withTone(id, picker.tone)} />
			</span>
		{/each}
	</div>
{:else}
	<p>No emoji for “{picker.query}”</p>
{/if}

<style>
	.grid {
		display: grid;
		grid-template-columns: repeat(var(--columns), 48px);
		grid-auto-rows: 48px;
		height: 288px;
		overflow: hidden;
	}

	/* A transparent border keeps the marked area 1px inside its cell. */
	span {
		display: grid;
		place-items: center;
		border: 1px solid transparent;
		border-radius: 4px;
		background-clip: padding-box;
	}

	.selected {
		background: var(--selected) padding-box;
		box-shadow: var(--selected-edge);
	}

	p {
		display: grid;
		place-items: center;
		height: 288px;
		color: var(--muted-text);
		font-size: 14px;
	}
</style>

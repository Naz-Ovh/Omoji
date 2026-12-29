<script lang="ts">
	import Emoji from '../components/Emoji.svelte';
	import { COLUMNS, type Picker } from './picker.svelte';

	let { picker }: { picker: Picker } = $props();
</script>

{#if picker.tones}
	<!-- Sits above its cell, computed from the grid metrics so it needs no DOM measuring. -->
	<div class="tones" style="--column:{picker.tones.anchor % COLUMNS};--row:{Math.floor(picker.tones.anchor / COLUMNS)}">
		{#each picker.tones.ids as id, variant (id)}
			<span class={{ selected: picker.tones.selected === variant }}>
				<Emoji {id} />
			</span>
		{/each}
	</div>
{/if}

<style>
	.tones {
		--width: 262px;
		position: absolute;
		left: clamp(2px, 10px + (var(--column) + 0.5) * (100% - 20px) / 8 - var(--width) / 2, 100% - var(--width) - 4px);
		top: calc(40px + var(--row) * 42px);
		display: grid;
		grid-template-columns: repeat(6, 1fr);
		grid-auto-rows: 42px;
		width: var(--width);
		padding: 4px;
		border: 1px solid var(--dark-line);
		border-radius: var(--r-s);
		background: var(--surface);
		box-shadow: 0 10px 24px -6px rgb(0 0 0 / 0.6);
		animation: rise 0.22s var(--ease-out);
	}

	@keyframes rise {
		from {
			opacity: 0;
			translate: 0 6px;
		}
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

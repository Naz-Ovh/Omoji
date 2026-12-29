<script lang="ts">
	import type { Picker } from './picker.svelte';

	let { picker }: { picker: Picker } = $props();
</script>

<div class="field">
	{#if picker.query}
		<span class="query">{picker.query}</span><span class="caret"></span>
	{:else}
		<span class="caret"></span><span class="placeholder">Search emoji…</span>
	{/if}
</div>

<style>
	.field {
		display: flex;
		align-items: center;
		height: 38px;
		margin: 0 10px 8px;
		padding: 0 10px;
		border: 1px solid var(--accent);
		border-radius: var(--r-s);
		background: var(--surface);
		font-size: 15px;
		white-space: pre;
	}

	.caret {
		width: 1px;
		height: 18px;
		background: var(--accent);
	}

	.placeholder {
		color: var(--text-muted);
	}
</style>

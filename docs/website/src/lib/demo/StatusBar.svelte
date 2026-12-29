<script lang="ts">
	import Emoji from '../components/Emoji.svelte';
	import type { Picker } from './picker.svelte';

	let { picker }: { picker: Picker } = $props();
</script>

<div class="status">
	{#if picker.pack.length}
		<span class="pack">
			{#each picker.pack as id, i (i)}
				<Emoji {id} size={20} />
			{/each}
		</span>
	{:else}
		<span class="title">{picker.status.title}</span>
	{/if}
	<span class="hint">{picker.status.hint}</span>
</div>

<style>
	.status {
		display: flex;
		align-items: center;
		justify-content: space-between;
		gap: 8px;
		height: 28px;
		padding: 0 10px;
		border-top: 1px solid var(--dark-line);
		background: var(--surface);
		font-size: 12px;
		white-space: nowrap;
	}

	.title {
		overflow: hidden;
		text-overflow: ellipsis;
	}

	.pack {
		display: flex;
		gap: 4px;
		min-width: 0;
		overflow: hidden;
	}

	.hint {
		flex: none;
		color: var(--text-muted);
	}
</style>

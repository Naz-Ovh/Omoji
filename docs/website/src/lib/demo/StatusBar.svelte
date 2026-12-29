<script lang="ts">
	import Emoji from '../components/Emoji.svelte';
	import type { Picker } from './picker.svelte';

	let { picker }: { picker: Picker } = $props();
</script>

<div class="status" role="status">
	{#if picker.pack.length}
		<!-- The strip keeps the newest items in view when it overflows. -->
		<span class="pack">
			<span>
				{#each picker.pack as id, i (i)}
					<Emoji {id} size={20} />
				{/each}
			</span>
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
		border-top: 1px solid var(--border);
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
		flex-direction: row-reverse;
		justify-content: flex-end;
		min-width: 0;
		overflow: hidden;
	}

	.pack > span {
		display: flex;
		gap: 4px;
	}

	.hint {
		flex: none;
		color: var(--text-muted);
	}
</style>

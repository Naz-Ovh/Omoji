<script lang="ts">
	import Emoji from '../components/Emoji.svelte';
	import Icon from './Icon.svelte';
	import { returnIcon } from './icons';
	import type { Picker } from './picker.svelte';

	let { picker }: { picker: Picker } = $props();
</script>

{#each picker.tray as id, i (i)}
	<span class="slot"><Emoji {id} size={24} /></span>
{/each}
<span class="insert">Insert <Icon path={returnIcon} size={16} stroke={1.8} /></span>

<style>
	.slot {
		display: grid;
		place-items: center;
		width: 34px;
		height: 34px;
	}

	.insert {
		display: flex;
		align-items: center;
		gap: 7px;
		height: 34px;
		margin-left: 8px;
		padding: 0 13px;
		border-radius: 4px;
		background: var(--accent);
		color: var(--on-accent);
		font-size: 14px;
		font-weight: 550;
	}
</style>

<script lang="ts">
	import Icon from './Icon.svelte';
	import { groupIcons } from './icons';
	import type { Picker } from './picker.svelte';

	let { picker }: { picker: Picker } = $props();
</script>

{#each groupIcons as path, group (path)}
	<!-- While a search is active, no group is marked. -->
	<span class={{ active: !picker.query && picker.group === group }}><Icon {path} /></span>
{/each}

<style>
	span {
		display: grid;
		place-items: center;
		width: 36px;
		height: 36px;
		border-radius: 4px;
		color: var(--muted-text);
	}

	.active {
		background: var(--accent);
		color: var(--on-accent);
	}
</style>

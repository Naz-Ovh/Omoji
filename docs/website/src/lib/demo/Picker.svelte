<script lang="ts">
	import type { Picker } from './picker.svelte';
	import SearchField from './SearchField.svelte';
	import TabBar from './TabBar.svelte';
	import Grid from './Grid.svelte';
	import StatusBar from './StatusBar.svelte';
	import TonePicker from './TonePicker.svelte';

	let { picker }: { picker: Picker } = $props();
</script>

<div class="picker">
	<SearchField {picker} />
	<TabBar {picker} />
	<Grid {picker} />
	<StatusBar {picker} />
	{#if picker.tones}
		<TonePicker {picker} />
	{/if}
</div>

<style>
	/* Colours and metrics of the app's picker. */
	.picker {
		--bg: var(--dark);
		--surface: #27272a;
		--selected: #3f3f48;
		--accent: #60a5fa;
		--text: #f4f4f5;
		--text-muted: #a1a1aa;
		position: relative;
		padding-top: 10px;
		overflow: hidden;
		border-radius: var(--r-m);
		border: 1px solid var(--dark-line);
		background: var(--bg);
		color: var(--text);
		line-height: 1.3;
		text-align: left;
	}
</style>

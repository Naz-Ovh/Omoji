<script lang="ts">
	import type { Outcome, Picker } from './picker.svelte';
	import SearchField from './SearchField.svelte';
	import TabBar from './TabBar.svelte';
	import Grid from './Grid.svelte';
	import StatusBar from './StatusBar.svelte';
	import TonePicker from './TonePicker.svelte';

	let { picker, onoutcome }: { picker: Picker; onoutcome: (outcome: Outcome) => void } = $props();

	let search = $state<SearchField>();
	let swallowClick = false;

	export function focus() {
		search?.focus();
	}

	function onkeydown(event: KeyboardEvent) {
		if (event.isComposing) return;
		const outcome = picker.handleKey({ key: event.key, shift: event.shiftKey, ctrl: event.ctrlKey || event.metaKey });
		if (outcome.type === 'ignored') return;
		event.preventDefault();
		onoutcome(outcome);
	}

	// A press outside the tone popup only closes it, as in the app.
	function onpointerdown(event: PointerEvent) {
		swallowClick = !!picker.tones && !(event.target as Element).closest('[data-tones]');
		if (swallowClick) picker.tones = null;
	}

	function onclickcapture(event: MouseEvent) {
		if (swallowClick) event.stopPropagation();
		swallowClick = false;
	}
</script>

<!-- svelte-ignore a11y_no_noninteractive_element_interactions (keys and presses bubble up from the controls inside) -->
<div
	class="picker"
	role="group"
	aria-label="omoji picker demo"
	{onkeydown}
	onpointerdowncapture={onpointerdown}
	{onclickcapture}
	onmousedown={(event) => {
		// Keeps typing focus in the search field while the mouse works the grid and tabs.
		if (!(event.target instanceof HTMLInputElement)) event.preventDefault();
	}}
>
	<SearchField bind:this={search} {picker} />
	<TabBar {picker} />
	<Grid {picker} {onoutcome} />
	<StatusBar {picker} />
	{#if picker.tones}
		<TonePicker {picker} {onoutcome} />
	{/if}
</div>

<style>
	.picker {
		--bg: #18181b;
		--surface: #27272a;
		--hover: #34343a;
		--selected: #3f3f48;
		--accent: #60a5fa;
		--text: #f4f4f5;
		--text-muted: #a1a1aa;
		--border: #3f3f46;
		position: relative;
		width: 100%;
		max-width: 356px;
		padding-top: 10px;
		overflow: hidden;
		border-radius: 12px;
		border: 1px solid var(--border);
		background: var(--bg);
		color: var(--text);
		line-height: 1.3;
		text-align: left;
		box-shadow:
			0 4px 10px rgb(24 24 27 / 0.14),
			0 28px 56px -18px rgb(24 24 27 / 0.45);
		user-select: none;
		-webkit-touch-callout: none;
	}

	.picker :global(:focus-visible) {
		outline-color: var(--accent);
	}
</style>

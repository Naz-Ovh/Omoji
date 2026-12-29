<script lang="ts">
	import { emoji } from '../emoji/sprite';
	import Emoji from '../components/Emoji.svelte';
	import { COLUMNS, ROWS, type Outcome, type Picker } from './picker.svelte';

	let { picker, onoutcome }: { picker: Picker; onoutcome: (outcome: Outcome) => void } = $props();

	const CELL = 42;
	const HOLD_MS = 450;

	let scroller = $state<HTMLDivElement>();
	let hold: { timer: number; x: number; y: number } | null = null;
	let held = false;
	let touch = false;

	let rows = $derived(
		Array.from({ length: Math.ceil(picker.results.length / COLUMNS) }, (_, row) =>
			picker.results.slice(row * COLUMNS, (row + 1) * COLUMNS)
		)
	);

	// Scrolls the grid alone, never the page, so the selected row stays visible.
	$effect(() => {
		const top = Math.floor(picker.selected / COLUMNS) * CELL;
		if (!scroller || !picker.results.length) return;
		if (top < scroller.scrollTop) scroller.scrollTop = top;
		else if (top + CELL > scroller.scrollTop + ROWS * CELL) scroller.scrollTop = top + CELL - ROWS * CELL;
	});

	function cancelHold() {
		if (hold) clearTimeout(hold.timer);
		hold = null;
	}

	// Touch has no right button or Shift: press and hold opens tones, or stages a toneless emoji.
	function onpointerdown(event: PointerEvent, index: number) {
		touch = event.pointerType !== 'mouse';
		held = false;
		cancelHold();
		if (!touch) return;
		const timer = window.setTimeout(() => {
			held = true;
			if (!picker.openTones(index)) onoutcome(picker.stage(index));
		}, HOLD_MS);
		hold = { timer, x: event.clientX, y: event.clientY };
	}

	function onpointermove(event: PointerEvent) {
		if (hold && Math.hypot(event.clientX - hold.x, event.clientY - hold.y) > 8) cancelHold();
	}

	function onclick(index: number) {
		if (!held) onoutcome(picker.activate(index));
		held = false;
	}

	function oncontextmenu(event: MouseEvent, index: number) {
		event.preventDefault();
		if (!touch) onoutcome(picker.stage(index));
	}
</script>

<div class="grid" id="demo-grid" role="grid" aria-label="Emoji" bind:this={scroller} onscroll={cancelHold}>
	{#each rows as ids, row (row)}
		<div class="row" role="row">
			{#each ids as id, column (id)}
				{const index = $derived(row * COLUMNS + column)}
				<button
					type="button"
					id="demo-cell-{index}"
					role="gridcell"
					tabindex="-1"
					aria-label={emoji[id].name}
					aria-selected={picker.selected === index}
					onclick={() => onclick(index)}
					oncontextmenu={(event) => oncontextmenu(event, index)}
					onpointerdown={(event) => onpointerdown(event, index)}
					{onpointermove}
					onpointerup={cancelHold}
					onpointercancel={cancelHold}
					onpointerleave={cancelHold}
				>
					<Emoji {id} decorative />
				</button>
			{/each}
		</div>
	{/each}
</div>

<style>
	.grid {
		height: 210px;
		margin: 0 10px 8px;
		overflow-y: auto;
		scrollbar-width: none;
	}

	.row {
		display: grid;
		grid-template-columns: repeat(8, 1fr);
	}

	button {
		display: grid;
		place-items: center;
		height: 42px;
		padding: 0;
		border: 1px solid transparent;
		border-radius: 8px;
		background: none;
	}

	@media (hover: hover) {
		button:hover {
			background: var(--hover);
		}
	}

	button[aria-selected='true'] {
		border-color: var(--accent);
		background: var(--selected);
	}
</style>

<script lang="ts">
	import Keycap from './Keycap.svelte';

	type Cap = { label: string } | { arrow: 'left' | 'up' | 'down' | 'right' };
	// Each row is a list of alternatives; an alternative is a chord of caps.
	const rows: { keys: Cap[][]; note?: string; action: string }[] = [
		{ keys: [[{ label: 'Super' }, { label: 'E' }]], action: 'Toggle the picker' },
		{ keys: [], note: 'Just type', action: 'Search 3,781 Unicode 16.0 emoji and CLDR keywords' },
		{
			keys: [[{ arrow: 'left' }], [{ arrow: 'up' }], [{ arrow: 'down' }], [{ arrow: 'right' }]],
			note: 'or scroll',
			action: 'Move selection'
		},
		{ keys: [[{ label: 'Tab' }], [{ label: 'Shift' }, { label: 'Tab' }]], action: 'Switch category tabs' },
		{ keys: [[{ label: 'Shift' }, { label: 'Enter' }]], action: 'Open the skin-tone picker' },
		{
			keys: [[{ label: 'Ctrl' }, { label: 'Enter' }]],
			note: 'or right-click',
			action: 'Stage emoji into the bottom-bar pack, up to 16'
		},
		{ keys: [[{ label: 'Backspace' }]], note: 'on empty search', action: 'Pop the last staged emoji from the pack' },
		{
			keys: [[{ label: 'Enter' }]],
			note: 'or left-click',
			action: 'Insert the staged pack or selected emoji, and copy it to the clipboard'
		},
		{ keys: [[{ label: 'Esc' }]], action: 'Clear search, then clear pack, then close' }
	];
</script>

<section id="shortcuts" class="wrap" aria-labelledby="shortcuts-title">
	<h2 id="shortcuts-title">Your hands stay on the keyboard.</h2>
	<table>
		<thead class="visually-hidden">
			<tr><th scope="col">Input</th><th scope="col">Action</th></tr>
		</thead>
		<tbody>
			{#each rows as row (row.action)}
				<tr>
					<th scope="row">
						<span class="keys">
							{#each row.keys as chord, i (i)}
								{#if i > 0 && !('arrow' in chord[0])}<span class="note">or</span>{/if}
								<span class="chord">
									{#each chord as cap, j (j)}
										<Keycap {...cap} />
									{/each}
								</span>
							{/each}
							{#if row.note}<span class="note">{row.note}</span>{/if}
						</span>
					</th>
					<td>{row.action}</td>
				</tr>
			{/each}
		</tbody>
	</table>
</section>

<style>
	section {
		display: grid;
		grid-template-columns: minmax(0, 5fr) minmax(0, 8fr);
		align-items: start;
		gap: 48px;
		padding-block: 150px 80px;
	}

	h2 {
		position: sticky;
		top: 40px;
		max-width: 9em;
	}

	table {
		width: 100%;
		border-collapse: collapse;
	}

	th,
	td {
		padding: 15px 0;
		border-bottom: 1px solid var(--line);
		text-align: left;
		font-weight: 400;
		vertical-align: middle;
	}

	tr:first-child > * {
		padding-top: 0;
	}

	th {
		width: 46%;
		padding-right: 20px;
	}

	td {
		color: var(--muted);
	}

	.keys {
		display: flex;
		flex-wrap: wrap;
		align-items: center;
		gap: 8px;
	}

	.chord {
		display: inline-flex;
		gap: 4px;
	}

	/* Arrow keys sit closer together than separate alternatives. */
	.chord:has(:global(.arrow)) + .chord {
		margin-left: -4px;
	}

	.note {
		color: var(--ink);
		font-size: 0.9375rem;
		font-weight: 500;
	}

	@media (max-width: 860px) {
		section {
			grid-template-columns: minmax(0, 1fr);
			gap: 36px;
			padding-block: 100px 56px;
		}

		h2 {
			position: static;
		}
	}

	@media (max-width: 520px) {
		tr {
			display: grid;
			gap: 10px;
			padding-block: 16px;
			border-bottom: 1px solid var(--line);
		}

		th,
		td,
		tr:first-child > * {
			width: auto;
			padding: 0;
			border: 0;
		}
	}
</style>

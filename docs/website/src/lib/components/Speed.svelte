<script lang="ts">
	const LAUNCH_MS = 18.4;
	const BUDGET_MS = 20;
	const ticks = [0, 5, 10, 15, 20];

	const rows = [
		{ metric: 'Warm launch to first frame', measured: ['18.40 ms'], budget: '≤ 20 ms' },
		{ metric: 'Warm memory (VmRSS / RssAnon)', measured: ['9.27 MB', '1.15 MB'], budget: '< 10 MB' },
		{ metric: 'Idle CPU while open', measured: ['0.00%'], budget: '0%' },
		{ metric: 'Release binary (ldd: libc.so.6 only)', measured: ['1.3 MB'], budget: 'none' }
	];
</script>

<section id="speed" aria-labelledby="speed-title">
	<div class="wrap">
		<div class="intro">
			<h2 id="speed-title">It only runs when you call it.</h2>
			<p>
				Nothing runs before you press the shortcut: the picker starts, shows, and exits. While it is open and idle, it
				uses 0% CPU.
			</p>
		</div>

		<figure>
			<figcaption>Warm launch to first frame, drawn to scale</figcaption>
			<div class="track" role="img" aria-label="{LAUNCH_MS.toFixed(2)} milliseconds of a {BUDGET_MS} millisecond budget">
				<div class="bar" style="width:{(LAUNCH_MS / BUDGET_MS) * 100}%">
					<span>{LAUNCH_MS.toFixed(2)} ms</span>
				</div>
			</div>
			<div class="scale" aria-hidden="true">
				{#each ticks as tick (tick)}
					<span style="left:{(tick / BUDGET_MS) * 100}%">{tick === BUDGET_MS ? `${tick} ms budget` : tick}</span>
				{/each}
			</div>
		</figure>

		<table>
			<thead>
				<tr><th scope="col">Metric</th><th scope="col">Measured</th><th scope="col">Budget</th></tr>
			</thead>
			<tbody>
				{#each rows as row (row.metric)}
					<tr>
						<th scope="row">{row.metric}</th>
						<td>
							{#each row.measured as value, i (value)}
								{#if i}<span class="slash">/</span>{/if}
								<span class="value">{value}</span>
							{/each}
						</td>
						<td class="budget">{row.budget}</td>
					</tr>
				{/each}
			</tbody>
		</table>
		<p class="source">Measured on <code>wayland-0</code>, built with <code>-o:speed -lto:thin</code>.</p>
	</div>
</section>

<style>
	section {
		padding-block: 110px;
		background: var(--white);
		border-block: 1px solid var(--line);
	}

	.intro {
		display: grid;
		grid-template-columns: 1fr 1fr;
		align-items: end;
		gap: 24px 48px;
	}

	h2 {
		max-width: 10em;
	}

	.intro p {
		max-width: 27rem;
		color: var(--muted);
	}

	figure {
		margin: 64px 0 80px;
	}

	figcaption {
		margin-bottom: 14px;
		font-weight: 550;
	}

	.track {
		height: 72px;
		border-radius: 16px;
		background:
			repeating-linear-gradient(90deg, transparent 0 calc(25% - 1px), #dcdce1 calc(25% - 1px) 25%),
			#f4f4f5;
		box-shadow: inset 0 0 0 1px var(--line);
	}

	.bar {
		display: flex;
		align-items: center;
		justify-content: flex-end;
		height: 100%;
		padding-right: 22px;
		border-radius: 16px 10px 10px 16px;
		background: linear-gradient(90deg, var(--amber-300), var(--amber-500));
		font-size: clamp(1.4rem, 3vw, 2rem);
		font-weight: 600;
		letter-spacing: -0.02em;
		font-variant-numeric: tabular-nums;
	}

	.scale {
		position: relative;
		height: 26px;
		margin-top: 8px;
		color: var(--muted);
		font-size: 0.8125rem;
		font-variant-numeric: tabular-nums;
	}

	.scale span {
		position: absolute;
		translate: -50% 0;
		white-space: nowrap;
	}

	.scale span:first-child {
		translate: none;
	}

	.scale span:last-child {
		translate: -100% 0;
		color: var(--ink);
		font-weight: 600;
	}

	table {
		width: 100%;
		border-collapse: collapse;
		font-variant-numeric: tabular-nums;
	}

	th,
	td {
		padding: 16px 0 16px 16px;
		border-bottom: 1px solid var(--line);
		text-align: right;
		font-weight: 400;
	}

	tr > :first-child {
		padding-left: 0;
		text-align: left;
	}

	thead th {
		padding-top: 0;
		border-bottom-color: var(--ink);
		font-size: 0.875rem;
		font-weight: 600;
	}

	.value {
		font-size: 1.25rem;
		font-weight: 550;
		white-space: nowrap;
	}

	.slash {
		margin-inline: 4px;
		color: var(--muted);
	}

	.budget {
		color: var(--muted);
		white-space: nowrap;
	}

	.source {
		margin-top: 16px;
		color: var(--muted);
		font-size: 0.875rem;
	}

	@media (max-width: 900px) {
		.intro {
			grid-template-columns: 1fr;
		}
	}

	@media (max-width: 760px) {
		section {
			padding-block: 80px;
		}

		/* The budget label needs the room of the tick before it. */
		.scale span:nth-last-child(2) {
			display: none;
		}

		figure {
			margin-block: 44px 56px;
		}

		th,
		td {
			padding-left: 10px;
			font-size: 0.875rem;
		}

		.value {
			display: inline-block;
			font-size: 1rem;
		}
	}
</style>

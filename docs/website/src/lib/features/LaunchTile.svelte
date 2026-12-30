<script lang="ts">
	import { inView } from './inview';

	// Measured release-build figures; keep in step with the Performance table in the repository README.
	const LAUNCH_MS = 8.4;
	const BUDGET_MS = 20;
	const facts = [
		{ label: 'CPU while open and idle', value: '0.00%' },
		{ label: 'Memory in use', value: '9.48 MB' },
		{ label: 'The whole binary', value: '1.38 MB' }
	];
	const bars = Array.from({ length: BUDGET_MS }, (_, ms) => Math.max(0, Math.min(1, LAUNCH_MS - ms)));

	let seen = $state(false);
	const watch = inView((now) => (seen ||= now));
</script>

<article {@attach watch}>
	<h2>Open before you blink.</h2>
	<p class="figure">{LAUNCH_MS.toFixed(1)}<span>ms</span></p>
	<div class={['bars', { seen }]} aria-hidden="true">
		{#each bars as fill, i (i)}
			<i style="--fill:{fill};--order:{i}"></i>
		{/each}
	</div>
	<p class="scale"><span>Launch to first frame</span><span>20 ms budget</span></p>
	<dl>
		{#each facts as fact (fact.label)}
			<div>
				<dt>{fact.label}</dt>
				<dd>{fact.value}</dd>
			</div>
		{/each}
	</dl>
</article>

<style>
	article {
		display: flex;
		flex-direction: column;
		background: var(--dark);
		color: #f4f4f5;
	}

	.figure {
		margin-top: 18px;
		font-size: clamp(4.5rem, 7.4vw, 6.25rem);
		font-weight: 600;
		line-height: 0.95;
		letter-spacing: -0.055em;
		font-variant-numeric: tabular-nums;
	}

	.figure span {
		margin-left: 0.18em;
		color: var(--amber-400);
		font-size: 0.32em;
		letter-spacing: -0.01em;
	}

	/* One bar per millisecond of the 20 ms budget. */
	.bars {
		display: flex;
		gap: 4px;
		height: 44px;
		margin-top: 24px;
	}

	i {
		flex: 1;
		border-radius: 3px;
		background: linear-gradient(to right, var(--amber-400) calc(var(--fill) * 100%), var(--dark-line) 0);
	}

	.seen i {
		animation: light 0.5s var(--ease-out) calc(var(--order) * 38ms) backwards;
	}

	@keyframes light {
		from {
			background: var(--dark-line);
			transform: scaleY(0.35);
		}
	}

	.scale {
		display: flex;
		justify-content: space-between;
		margin-top: 8px;
		color: #a1a1aa;
		font-size: 0.8125rem;
	}

	dl {
		margin: auto 0 0;
		padding-top: 22px;
	}

	dl div {
		display: flex;
		justify-content: space-between;
		padding-block: 9px;
		border-top: 1px solid #2e2e33;
		font-size: 0.9375rem;
	}

	dl div:last-child {
		padding-bottom: 0;
	}

	dt {
		color: #a1a1aa;
	}

	dd {
		margin: 0;
		font-weight: 600;
		font-variant-numeric: tabular-nums;
	}
</style>

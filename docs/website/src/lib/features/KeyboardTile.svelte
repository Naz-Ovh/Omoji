<script lang="ts">
	import { inView } from './inview';
	import { rows, shortcuts } from './shortcuts';

	let current = $state(0);
	let visible = $state(false);
	/** The visitor picked a shortcut, so the tour stops for good. */
	let taken = $state(false);

	const active = $derived(shortcuts[current]);
	const watch = inView((now) => (visible = now));

	$effect(() => {
		if (!visible || taken || matchMedia('(prefers-reduced-motion: reduce)').matches) return;
		const timer = setInterval(() => (current = (current + 1) % shortcuts.length), 2400);
		return () => clearInterval(timer);
	});

	function pick(index: number) {
		taken = true;
		current = index;
	}
</script>

<article {@attach watch}>
	<h2>Your hands never leave the keys.</h2>
	<p class="action">{active.action}</p>

	<div class="board" aria-hidden="true">
		{#each rows as row, r (r)}
			<div class="row">
				{#each row as key (key.id)}
					<span class={['key', { lit: active.keys.includes(key.id), wide: key.units > 1 }]} style="--units:{key.units}">
						{key.label}
					</span>
				{/each}
			</div>
		{/each}
	</div>

	<div class="picks">
		{#each shortcuts as shortcut, i (shortcut.name)}
			<button
				type="button"
				aria-pressed={i === current}
				aria-label="{shortcut.keys.join(' + ')}: {shortcut.action}"
				onclick={() => pick(i)}
			>
				{shortcut.name}
			</button>
		{/each}
	</div>
</article>

<style>
	article {
		display: flex;
		flex-direction: column;
		container-type: inline-size;
		border: 1px solid var(--line);
		background: var(--white);
	}

	.action {
		margin-top: 6px;
		color: var(--muted);
	}

	.board {
		--gap: 0.8cqi;
		display: grid;
		gap: var(--gap);
		margin-block: 24px 20px;
		user-select: none;
	}

	.row {
		display: flex;
		gap: var(--gap);
	}

	/* A key of n units also spans the n - 1 gaps it replaces, so the rows end flush. */
	.key {
		flex: var(--units) 1 calc((var(--units) - 1) * var(--gap));
		display: grid;
		place-items: center;
		min-width: 0;
		height: clamp(20px, 5.7cqi, 50px);
		overflow: hidden;
		border: 1px solid var(--line);
		border-radius: clamp(4px, 1cqi, var(--r-s));
		background: var(--page);
		color: #a1a1aa;
		font-size: clamp(0.5rem, 1.75cqi, 0.875rem);
		font-weight: 550;
		line-height: 1;
		transition:
			transform 0.35s var(--spring),
			background-color 0.2s ease,
			border-color 0.2s ease,
			color 0.2s ease;
	}

	.lit {
		transform: translateY(2px) scale(0.96);
		border-color: var(--amber-400);
		background: var(--amber-400);
		color: var(--ink);
	}

	.picks {
		display: flex;
		flex-wrap: wrap;
		gap: 6px;
		margin-top: auto;
	}

	button {
		padding: 6px 13px;
		border: 0;
		border-radius: var(--r-full);
		background: transparent;
		color: var(--muted);
		font-size: 0.875rem;
		font-weight: 550;
		transition:
			background-color 0.2s ease,
			color 0.2s ease;
	}

	button:hover {
		background: #f0f0f2;
		color: var(--ink);
	}

	button[aria-pressed='true'] {
		background: var(--ink);
		color: var(--white);
	}

	@container (max-width: 480px) {
		.wide {
			font-size: 0.375rem;
		}
	}
</style>

<script lang="ts">
	import Emoji from '../components/Emoji.svelte';

	let { message, inserted, leaving }: { message: string; inserted: number[]; leaving: boolean } = $props();
</script>

<div class="composer">
	{#key message}
		<span class={['line', { leaving }]}>
			<span class="text">{message}</span>
			{#each inserted as id, i (i)}
				<span class="landed" style="--order:{i}"><Emoji {id} size={29} /></span>
			{/each}
			<span class="caret"></span>
		</span>
	{/key}
	<span class="send">
		<svg viewBox="0 0 16 16" width="19" height="19">
			<path d="M8 13V3.5M4 7l4-4 4 4" />
		</svg>
	</span>
</div>

<style>
	.composer {
		display: flex;
		align-items: center;
		justify-content: space-between;
		height: 70px;
		padding: 0 11px 0 22px;
		border: 1px solid var(--line);
		border-radius: var(--r-m);
		background: var(--white);
		box-shadow: var(--lift);
		font-size: 20.5px;
		font-weight: 500;
	}

	.line {
		display: flex;
		align-items: center;
		white-space: pre;
		animation: enter 0.4s var(--ease-out);
		transition:
			opacity 0.3s ease,
			translate 0.3s ease;
	}

	.line.leaving {
		opacity: 0;
		translate: 0 -8px;
	}

	.caret {
		width: 2px;
		height: 27px;
		margin-left: 2px;
		background: var(--amber-600);
	}

	.landed {
		display: flex;
		animation: land 0.7s var(--spring) calc(var(--order) * 90ms) both;
	}

	.send {
		display: grid;
		place-items: center;
		width: 48px;
		height: 48px;
		border-radius: var(--r-s);
		background: var(--ink);
		color: var(--white);
	}

	path {
		fill: none;
		stroke: currentColor;
		stroke-width: 1.8;
		stroke-linecap: round;
		stroke-linejoin: round;
	}

	@keyframes enter {
		from {
			opacity: 0;
			translate: 0 8px;
		}
	}

	@keyframes land {
		from {
			opacity: 0;
			transform: translateY(34px) scale(1.9);
		}

		25% {
			opacity: 1;
		}
	}
</style>

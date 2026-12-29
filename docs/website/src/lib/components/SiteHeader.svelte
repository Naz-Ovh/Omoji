<script lang="ts">
	import icon from '../assets/omoji-icon.svg';
	import Wordmark from '../brand/Wordmark.svelte';
	import { repository } from '../links';
</script>

<header class="wrap">
	<a class="brand" href="/">
		<img src={icon} alt="" width="40" height="40" />
		<Wordmark height={25} />
	</a>
	<a class="pill" href={repository}>
		GitHub
		<svg viewBox="0 0 8 12" width="7" height="11" aria-hidden="true">
			<path d="M1.5 1.5 6 6l-4.5 4.5" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" />
		</svg>
	</a>
</header>

<style>
	header {
		position: relative;
		z-index: 1;
		display: flex;
		align-items: center;
		justify-content: space-between;
		height: 76px;
	}

	.brand {
		display: flex;
		align-items: center;
		gap: 11px;
		text-decoration: none;
	}

	.pill {
		display: inline-flex;
		align-items: center;
		gap: 9px;
		padding: 8px 18px 8px 20px;
		border-radius: var(--r-full);
		background: var(--ink);
		color: var(--white);
		font-weight: 500;
		font-size: 0.9375rem;
		text-decoration: none;
	}

	.pill:hover {
		background: #3f3f46;
	}

	@media (max-width: 899px) {
		header {
			height: 64px;
		}
	}
</style>

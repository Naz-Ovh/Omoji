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
	<nav aria-label="Page">
		<a class="section" href="#shortcuts">Shortcuts</a>
		<a class="section" href="#speed">Speed</a>
		<a class="section" href="#install">Install</a>
		<a class="pill" href={repository}>
			GitHub
			<svg viewBox="0 0 8 12" width="7" height="11" aria-hidden="true">
				<path d="M1.5 1.5 6 6l-4.5 4.5" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" />
			</svg>
		</a>
	</nav>
</header>

<style>
	header {
		display: flex;
		align-items: center;
		justify-content: space-between;
		gap: 16px;
		height: 80px;
		--page-width: 1280px;
		position: relative;
		z-index: 2;
	}

	.brand {
		display: flex;
		align-items: center;
		gap: 11px;
		text-decoration: none;
	}

	nav {
		display: flex;
		align-items: center;
		gap: clamp(16px, 3vw, 34px);
		font-weight: 500;
		font-size: 1rem;
	}

	.section {
		text-decoration: none;
		padding-block: 8px;
	}

	.section:hover {
		text-decoration: underline;
	}

	.pill {
		display: inline-flex;
		align-items: center;
		gap: 9px;
		padding: 9px 20px 9px 22px;
		border-radius: 99px;
		background: var(--ink);
		color: var(--white);
		text-decoration: none;
		box-shadow: 0 8px 18px -10px rgb(24 24 27 / 0.6);
	}

	.pill:hover {
		background: #333338;
	}

	@media (max-width: 620px) {
		.section {
			display: none;
		}
	}
</style>

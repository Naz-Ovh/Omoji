<script lang="ts">
	import icon from '../assets/omoji-icon.svg';
	import Wordmark from '../brand/Wordmark.svelte';
	import { latestRelease, repository } from '../links';
</script>

<footer>
	<div class="wrap">
		<span class="brand">
			<img src={icon} alt="" width="32" height="32" loading="lazy" />
			<Wordmark height={20} />
		</span>
		<nav aria-label="Project">
			<a href={repository}>GitHub</a>
			<a href={latestRelease}>Releases</a>
			<a href="https://odin-lang.org">Written in Odin</a>
		</nav>
	</div>
</footer>

<style>
	footer {
		padding-block: 32px;
		border-top: 1px solid var(--line);
		background: var(--white);
	}

	.wrap {
		display: flex;
		flex-wrap: wrap;
		align-items: center;
		justify-content: space-between;
		gap: 18px;
	}

	.brand {
		display: flex;
		align-items: center;
		gap: 9px;
	}

	nav {
		display: flex;
		flex-wrap: wrap;
		gap: 26px;
		font-size: 0.9375rem;
		font-weight: 500;
	}
</style>

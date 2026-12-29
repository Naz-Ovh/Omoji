<script lang="ts">
	import Downloads from './Downloads.svelte';
	import InstallCommand from './InstallCommand.svelte';
</script>

<div class="intro">
	<h1>
		Easy emoji <br class="stack" />picker <br class="flow" />for <br class="stack" /><span class="highlight">Linux</span>
	</h1>
	<p class="lead">Press Super+E, search, hit Enter. No background daemon, first frame in under 20&nbsp;ms.</p>
	<InstallCommand />
	<Downloads />
</div>

<style>
	h1 {
		font-size: min(5.25rem, 6.2vw, 10.4vh);
		line-height: 1.06;
		letter-spacing: -0.038em;
		font-weight: 600;
	}

	.flow {
		display: none;
	}

	.highlight {
		display: inline-block;
		margin-left: -0.06em;
		padding: 0 0.22em 0.05em;
		border-radius: var(--r-full);
		background: var(--amber-100);
		box-shadow: inset 0 0 0 1px rgb(245 158 11 / 0.24);
	}

	.lead {
		max-width: 29rem;
		margin: 2.6vh 0 3.4vh;
		color: var(--muted);
		font-size: clamp(1.0625rem, 1.4vw, 1.25rem);
		line-height: 1.5;
	}

	@media (max-width: 899px) {
		h1 {
			font-size: clamp(2.5rem, 11.4vw, 4.25rem);
		}

		.stack {
			display: none;
		}

		.flow {
			display: inline;
		}

		.lead {
			margin: 14px 0 18px;
		}
	}
</style>

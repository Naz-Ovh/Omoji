<script lang="ts">
	import HeroBackdrop from './HeroBackdrop.svelte';
</script>

<section class="hero" aria-labelledby="hero-title">
	<HeroBackdrop />
	<div class="copy wrap">
		<h1 id="hero-title">
			Easy emoji picker<br />
			for <span class="highlight">Wayland</span>
		</h1>
		<p>Press Super+E, search, hit Enter. No background daemon, and the first frame shows in under 20&nbsp;ms.</p>
		<a class="cta" href="#install"><span class="dot"></span>Install omoji</a>
	</div>
</section>

<style>
	.hero {
		position: relative;
		padding-block: 30px 36px;
	}

	.copy {
		position: relative;
		z-index: 1;
		display: flex;
		flex-direction: column;
		align-items: center;
		text-align: center;
		pointer-events: none;
	}

	.copy > * {
		pointer-events: auto;
	}

	h1 {
		font-size: clamp(2.35rem, 8.6vw, 4.875rem);
		line-height: 1.1;
		letter-spacing: -0.038em;
	}

	.highlight {
		display: inline-block;
		padding: 0 0.22em 0.04em;
		margin-top: 0.04em;
		border-radius: 99px;
		background: var(--amber-100);
		box-shadow: inset 0 0 0 1px rgb(245 158 11 / 0.22);
	}

	p {
		max-width: 34rem;
		text-wrap: balance;
		margin-top: 20px;
		color: var(--muted);
		font-size: clamp(1.0625rem, 1.5vw, 1.25rem);
		line-height: 1.45;
	}

	.cta {
		display: inline-flex;
		align-items: center;
		gap: 10px;
		margin-top: 24px;
		padding: 13px 28px 13px 24px;
		border-radius: 99px;
		background: var(--ink);
		color: var(--white);
		font-weight: 500;
		text-decoration: none;
		box-shadow: 0 14px 26px -14px rgb(24 24 27 / 0.65);
		transition:
			transform 0.3s var(--ease-out),
			box-shadow 0.3s var(--ease-out);
	}

	.cta:hover {
		transform: translateY(-2px);
		box-shadow: 0 20px 30px -14px rgb(24 24 27 / 0.55);
	}

	.dot {
		width: 9px;
		height: 9px;
		border-radius: 50%;
		background: var(--amber-400);
	}

	@media (max-width: 767px) {
		.hero {
			padding-block: 92px 40px;
		}
	}
</style>

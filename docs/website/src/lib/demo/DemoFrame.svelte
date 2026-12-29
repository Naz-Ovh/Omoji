<script lang="ts">
	import ChatWindow from './ChatWindow.svelte';
</script>

<section class="demo wrap" aria-label="Try the picker">
	<div class="glow" aria-hidden="true"></div>
	<div class="frame">
		<ChatWindow />
	</div>
</section>

<style>
	.demo {
		position: relative;
		isolation: isolate;
		--page-width: 1000px;
		--gutter: clamp(8px, 4vw, 48px);
		animation: rise 1.3s var(--ease-out) both;
	}

	.frame {
		position: relative;
		padding: clamp(6px, 1.4vw, 14px);
		border-radius: clamp(20px, 3vw, 32px);
		background: rgb(255 255 255 / 0.55);
		border: 1px solid rgb(255 255 255 / 0.9);
		box-shadow:
			0 0 0 1px rgb(24 24 27 / 0.06),
			0 40px 80px -36px rgb(24 24 27 / 0.3);
		backdrop-filter: blur(14px);
	}

	/* Warm light spilling from the two lower corners of the frame. */
	.glow {
		position: absolute;
		inset: 22% -220px -170px;
		background:
			radial-gradient(closest-side, rgb(251 191 36 / 0.5), transparent) left bottom / 46% 78% no-repeat,
			radial-gradient(closest-side, rgb(253 224 71 / 0.55), transparent) right bottom / 46% 78% no-repeat;
		pointer-events: none;
	}

	@keyframes rise {
		from {
			translate: 0 48px;
		}
	}
</style>

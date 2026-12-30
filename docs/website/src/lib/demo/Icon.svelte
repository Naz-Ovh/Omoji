<script lang="ts">
	let { path, size = 20, stroke = 1.5 }: { path: string; size?: number; stroke?: number } = $props();
</script>

<svg viewBox="0 0 20 20" width={size} height={size} stroke-width={stroke}><path d={path} /></svg>

<style>
	svg {
		flex: none;
		fill: none;
		stroke: currentColor;
		stroke-linecap: round;
		stroke-linejoin: round;
	}
</style>

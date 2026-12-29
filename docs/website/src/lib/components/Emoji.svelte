<script lang="ts">
	import { emoji, tileStyle } from '../emoji/sprite';

	let { id, size = 26, decorative = false }: { id: number; size?: number; decorative?: boolean } = $props();
</script>

<span
	class="sprite"
	style="{tileStyle(id)};--size:{size}px"
	role={decorative ? undefined : 'img'}
	aria-label={decorative ? undefined : emoji[id].name}
	aria-hidden={decorative ? 'true' : undefined}
></span>

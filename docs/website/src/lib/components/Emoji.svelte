<script lang="ts">
	import { tileStyle } from '../emoji/sprite';

	let { id, size = 26 }: { id: number; size?: number } = $props();
</script>

<span class="sprite" style="{tileStyle(id)};--size:{size}px"></span>

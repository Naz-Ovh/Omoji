<script lang="ts">
	import Icon from './Icon.svelte';
	import { searchIcon } from './icons';
	import { TONE_COLORS, type Picker } from './picker.svelte';

	let { picker }: { picker: Picker } = $props();
</script>

<span class="icon"><Icon path={searchIcon} /></span>
<span class="field">
	{#if picker.query}
		<span>{picker.query}</span><span class="caret"></span>
	{:else}
		<span class="caret"></span><span class="placeholder">Search</span>
	{/if}
</span>
{#if picker.choosingTone}
	<span class="tones">
		{#each TONE_COLORS as color, tone (color)}
			<span class={['dot', { chosen: picker.tone === tone }]} style="--tone:{color}"></span>
		{/each}
	</span>
{:else}
	<span class="name">{picker.name}</span>
	<span class="dot current" style="--tone:{TONE_COLORS[picker.tone]}"></span>
{/if}

<style>
	.icon {
		display: flex;
		color: var(--muted-text);
	}

	.field {
		display: flex;
		flex: 1 0 auto;
		align-items: center;
		font-size: 17px;
		white-space: pre;
	}

	.caret {
		width: 2px;
		height: 21px;
		margin-inline: 1px 2px;
		background: var(--accent);
	}

	.placeholder {
		color: var(--muted-text);
	}

	.name {
		overflow: hidden;
		min-width: 0;
		max-width: 220px;
		color: var(--muted-text);
		font-size: 14px;
		text-overflow: ellipsis;
		white-space: nowrap;
	}

	.name::first-letter {
		text-transform: uppercase;
	}

	.tones {
		display: flex;
		gap: 9px;
	}

	.dot {
		flex: none;
		width: 22px;
		height: 22px;
		border-radius: var(--r-full);
		outline: 0 solid transparent;
		outline-offset: 2.5px;
		background: var(--tone);
		box-shadow: inset 0 0 0 1px rgb(0 0 0 / 0.17);
	}

	.current {
		outline: 1.5px solid color-mix(in srgb, var(--text) 32%, transparent);
	}

	.chosen {
		outline: 2px solid var(--text);
	}
</style>

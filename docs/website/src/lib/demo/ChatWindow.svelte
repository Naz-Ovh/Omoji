<script lang="ts">
	import { tick } from 'svelte';
	import { idOf, baseCount, totalCount } from '../emoji/sprite';
	import Emoji from '../components/Emoji.svelte';
	import { Picker, type Outcome } from './picker.svelte';
	import PickerView from './Picker.svelte';
	import Composer from './Composer.svelte';
	import { openingMessages, otherChats, type Segment } from './chat';

	const picker = new Picker();
	const messages = $state([...openingMessages]);

	let view = $state<PickerView>();
	let composer = $state<Composer>();
	let opener = $state<HTMLButtonElement>();
	let log = $state<HTMLDivElement>();
	let reply = $state<HTMLDivElement>();

	async function onoutcome(outcome: Outcome) {
		if (outcome.type !== 'insert' && outcome.type !== 'closed') return;
		// Focusing the message box on a touch screen would raise the keyboard uninvited.
		const touch = matchMedia('(pointer: coarse)').matches;
		if (outcome.type === 'insert') composer?.insert(outcome.ids, !touch);
		await tick();
		if (outcome.type === 'closed' || touch) opener?.focus({ preventScroll: true });
		// Brings the result into view when the message box is still below the fold.
		reply?.scrollIntoView({ block: 'nearest', behavior: 'smooth' });
	}

	async function reopen() {
		picker.reopen();
		await tick();
		if (!matchMedia('(pointer: coarse)').matches) view?.focus();
	}

	async function send(body: Segment[]) {
		messages.push({ author: 'You', body, own: true });
		await tick();
		if (log) log.scrollTop = log.scrollHeight;
	}
</script>

<div class="window">
	<aside aria-hidden="true">
		<p class="chat active">
			<strong>Lunch plans</strong>
			<span>Maya: Theo orders</span>
		</p>
		{#each otherChats as chat (chat.name)}
			<p class="chat">
				<strong>{chat.name}</strong>
				<span>{chat.preview}</span>
			</p>
		{/each}
	</aside>

	<div class="conversation">
		<div class="title">
			<strong>Lunch plans</strong>
			<span>Maya, Theo and you</span>
		</div>

		<div class="stage">
			<div class="log" bind:this={log} role="log" aria-label="Messages">
				{#each messages as message, i (i)}
					<div class={['message', { own: message.own }]}>
						<span class="author">{message.author}</span>
						<p>
							{#each message.body as part, j (j)}
								{#if typeof part === 'number'}<Emoji id={part} size={20} />{:else}{part}{/if}
							{/each}
						</p>
					</div>
				{/each}
			</div>

			{#if picker.open}
				<div class="popup">
					<PickerView bind:this={view} {picker} {onoutcome} />
				</div>
			{/if}
		</div>

		<div class="reply" bind:this={reply}>
			{#if !picker.open}
				<button type="button" class="opener" bind:this={opener} onclick={reopen}>
					<Emoji id={idOf('😀')} size={20} decorative />
					Open the picker
				</button>
			{/if}
			<Composer bind:this={composer} onsend={send} />
		</div>
	</div>
</div>

<p class="note">
	<span class="fine">Click the search box and type. Try “party” or “thumbs”, then press Enter.</span>
	<span class="coarse">Tap to insert. Press and hold for skin tones or to add to the pack.</span>
	The demo carries {totalCount} emoji ({baseCount} plus skin tones). The app has 3,781.
</p>

<style>
	.window {
		display: grid;
		grid-template-columns: 228px minmax(0, 1fr);
		height: 540px;
		overflow: hidden;
		border-radius: 18px;
		background: var(--white);
		font-size: 0.9375rem;
		line-height: 1.45;
		box-shadow: 0 0 0 1px rgb(24 24 27 / 0.07);
	}

	aside {
		padding: 14px 10px;
		border-right: 1px solid var(--line);
		background: #f7f7f8;
	}

	.chat {
		display: grid;
		padding: 9px 12px;
		border-radius: 10px;
		margin-bottom: 2px;
	}

	.chat.active {
		background: var(--white);
		box-shadow: 0 1px 2px rgb(24 24 27 / 0.08);
	}

	.chat strong,
	.title strong {
		font-weight: 600;
	}

	.chat span,
	.title span,
	.author {
		color: var(--muted);
		font-size: 0.8125rem;
	}

	.conversation {
		display: flex;
		flex-direction: column;
		min-height: 0;
	}

	.title {
		display: flex;
		align-items: baseline;
		gap: 10px;
		padding: 13px 20px;
		border-bottom: 1px solid var(--line);
		white-space: nowrap;
		overflow: hidden;
	}

	.stage {
		position: relative;
		flex: 1;
		min-height: 0;
	}

	.log {
		height: 100%;
		overflow-y: auto;
		padding: 16px 20px;
		scrollbar-width: thin;
	}

	.message {
		display: grid;
		justify-items: start;
		margin-bottom: 14px;
		max-width: min(30rem, 100%);
	}

	.message p {
		padding: 8px 13px;
		border-radius: 14px;
		background: #f1f1f3;
		white-space: pre-wrap;
		overflow-wrap: anywhere;
	}

	.message p :global(.sprite) {
		vertical-align: -5px;
	}

	.message.own p {
		background: var(--amber-100);
	}

	.popup {
		position: absolute;
		top: -32px;
		right: 14px;
		width: 356px;
		animation: pop 0.25s var(--ease-out);
	}

	@keyframes pop {
		from {
			transform: translateY(8px) scale(0.98);
		}
	}

	.reply {
		position: relative;
		padding: 0 16px 16px;
		scroll-margin-bottom: 24px;
	}

	.opener {
		position: absolute;
		bottom: calc(100% + 10px);
		right: 16px;
		display: inline-flex;
		align-items: center;
		gap: 9px;
		padding: 10px 18px 10px 14px;
		border: 0;
		border-radius: 99px;
		background: var(--ink);
		color: var(--white);
		font-weight: 500;
		box-shadow: 0 14px 26px -12px rgb(24 24 27 / 0.6);
	}

	.note {
		max-width: 46rem;
		margin: 14px auto 0;
		color: var(--muted);
		font-size: 0.875rem;
		text-align: center;
	}

	.coarse {
		display: none;
	}

	@media (pointer: coarse) {
		.coarse {
			display: inline;
		}

		.fine {
			display: none;
		}
	}

	/* Keeps messages clear of the picker beside them. */
	@media (min-width: 601px) {
		.message {
			max-width: calc(100% - 366px);
		}
	}

	@media (max-width: 820px) {
		.window {
			grid-template-columns: minmax(0, 1fr);
		}

		aside {
			display: none;
		}
	}

	/* On a phone the picker docks above the message box, as a keyboard would. */
	@media (max-width: 600px) {
		.window {
			height: 620px;
		}

		.popup {
			top: auto;
			bottom: 8px;
			right: 0;
			left: 0;
			margin-inline: auto;
			width: min(356px, 100% - 12px);
		}

		.title span {
			overflow: hidden;
			text-overflow: ellipsis;
		}
	}
</style>

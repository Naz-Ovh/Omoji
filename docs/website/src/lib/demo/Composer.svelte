<script lang="ts">
	import { emoji, tileStyle } from '../emoji/sprite';
	import type { Segment } from './chat';

	let { onsend }: { onsend: (segments: Segment[]) => void } = $props();

	const BLANK = 'data:image/gif;base64,R0lGODlhAQABAAAAACH5BAEKAAEALAAAAAABAAEAAAICTAEAOw==';

	// The editable area's children are managed here by hand; Svelte renders nothing inside it.
	let editor = $state<HTMLDivElement>();
	// Where the caret last was, kept so the picker can insert there after taking focus.
	let caret: Range | null = null;

	function remember() {
		const selection = document.getSelection();
		if (editor && selection?.rangeCount && editor.contains(selection.anchorNode)) {
			caret = selection.getRangeAt(0).cloneRange();
		}
	}

	function end(): Range {
		const range = document.createRange();
		range.selectNodeContents(editor!);
		range.collapse(false);
		return range;
	}

	function image(id: number): HTMLImageElement {
		const img = document.createElement('img');
		img.src = BLANK;
		img.alt = emoji[id].char;
		img.className = 'sprite';
		img.style.cssText = `${tileStyle(id)};--size:20px`;
		img.dataset.id = String(id);
		return img;
	}

	/** Inserts emoji at the caret, replacing any selected text. */
	export function insert(ids: number[], focus: boolean) {
		if (!editor) return;
		const range = caret && editor.contains(caret.startContainer) ? caret : end();
		range.deleteContents();
		const images = ids.map(image);
		const fragment = document.createDocumentFragment();
		fragment.append(...images);
		range.insertNode(fragment);
		range.setStartAfter(images[images.length - 1]);
		range.collapse(true);
		caret = range;
		if (!focus) return;
		editor.focus({ preventScroll: true });
		document.getSelection()?.removeAllRanges();
		document.getSelection()?.addRange(range);
	}

	function segments(node: Node): Segment[] {
		if (node instanceof HTMLImageElement) return [Number(node.dataset.id)];
		if (node.nodeType === Node.TEXT_NODE) return [node.textContent ?? ''];
		return [...node.childNodes].flatMap(segments);
	}

	function send() {
		if (!editor) return;
		const content = segments(editor);
		if (!content.some((part) => typeof part === 'number' || part.trim())) return;
		onsend(content);
		editor.replaceChildren();
		caret = null;
	}
</script>

<svelte:document onselectionchange={remember} />

<div class="composer">
	<div
		bind:this={editor}
		class="editor"
		contenteditable="plaintext-only"
		role="textbox"
		tabindex="0"
		aria-label="Message"
		data-placeholder="Write a reply"
		onkeydown={(event) => {
			if (event.key !== 'Enter' || event.isComposing) return;
			event.preventDefault();
			send();
		}}
		oninput={() => {
			// Browsers leave a stray line break behind, which would hide the placeholder.
			if (editor && !editor.textContent && !editor.querySelector('img')) editor.replaceChildren();
		}}
	></div>
	<button type="button" class="send" onclick={send}>Send</button>
</div>

<style>
	.composer {
		display: flex;
		align-items: flex-end;
		gap: 10px;
		padding: 8px 8px 8px 14px;
		border: 1px solid var(--line);
		border-radius: 14px;
		background: var(--white);
	}

	.composer:focus-within {
		border-color: var(--amber-600);
	}

	.editor {
		flex: 1;
		min-width: 0;
		padding-block: 5px;
		font-size: 0.9375rem;
		line-height: 22px;
		overflow-wrap: anywhere;
		white-space: pre-wrap;
		outline: none;
	}

	.editor:empty::before {
		content: attr(data-placeholder);
		color: #6b6b73;
	}

	.editor :global(img) {
		vertical-align: -5px;
		margin-inline: 1px;
	}

	.send {
		padding: 6px 16px;
		border: 0;
		border-radius: 9px;
		background: var(--ink);
		color: var(--white);
		font-size: 0.875rem;
		font-weight: 500;
	}
</style>

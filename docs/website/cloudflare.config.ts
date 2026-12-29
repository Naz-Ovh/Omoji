// Publishes the static build at omoji.naz.ovh. `just site-deploy` passes the build folder to `cf deploy`.
export default {
	worker: {
		name: 'omoji',
		compatibilityDate: '2026-12-01',
		domains: ['omoji.naz.ovh'],
		assets: { notFoundHandling: '404-page' }
	}
};

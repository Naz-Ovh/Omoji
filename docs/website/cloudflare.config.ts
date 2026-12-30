// Publishes the static build at omoji.naz.ovh. `just site-deploy` passes the build folder to `cf deploy`.
export default {
	accountId: '1b42ba38ff62056bd4bda2fed0cb32af',
	worker: {
		name: 'omoji',
		compatibilityDate: '2026-12-01',
		domains: ['omoji.naz.ovh'],
		assets: { notFoundHandling: '404-page' }
	}
};

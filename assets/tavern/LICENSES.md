# Bundled JavaScript libraries

These files are injected into the frontend-card WebView. They are unmodified
upstream builds.

| File | Project | Version | License |
| --- | --- | --- | --- |
| jquery.min.js | jQuery | 3.7.1 | MIT |
| lodash.min.js | Lodash | 4.17.21 | MIT |
| zod.umd.js | Zod | 3.23.8 | MIT |
| vue.global.prod.js | Vue.js | 3.5.13 | MIT |
| showdown.min.js | Showdown | 2.1.0 | MIT |
| toastr.min.js / toastr.min.css | Toastr | 2.1.4 | MIT |
| js-yaml.min.js | js-yaml | 4.1.0 | MIT |
| sortable.min.js | SortableJS | 1.15.2 | MIT |

`shim.js` is Kelivo's own clean-room compatibility layer. JS-Slash-Runner code
is not copied because its PolyForm Noncommercial license is incompatible with
Kelivo's AGPL license.
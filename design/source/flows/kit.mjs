// What the files beside this one are written with. A way through the app is a tree: a screen and what leads on from it.
//   at('screen-id', …)   a drawn screen of ../screens        step('글', …)   something without an own drawn screen
//   go('way-id')         goes on in another way
//   tap('버튼', …)       somebody presses it                 when('이럴 때', …)   it happens by itself, or only then
// A use case: left and right are the people [name, note]; what is the picture: { text, who (their numbers), plan, also };
// rows is the table: { do, steps, other, end }, and by for who does it when that is not clear.
export const at = (screen, ...ways) => ({ screen, ways });
export const step = (text, ...ways) => ({ text, ways });
export const go = (id) => ({ go: id, ways: [] });
export const tap = (label, to) => ({ label, to: typeof to === 'string' ? at(to) : to });
export const when = (label, to) => ({ ...tap(label, to), auto: true });

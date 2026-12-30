import {physicsBank} from './bank.js?v=172';
function render(){
 physicsBank(document.querySelector('main'),location.hash.slice(1).split('/'));
 window.scrollTo(0,0);
}
window.addEventListener('hashchange',render);
render();

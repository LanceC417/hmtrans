import { createApp } from 'vue';
import './styles/site.css';
import HomePage from './pages/HomePage.vue';
import PrivacyPage from './pages/PrivacyPage.vue';
import ConnectionHelpPage from './pages/ConnectionHelpPage.vue';

const pages = {
  home: HomePage,
  privacy: PrivacyPage,
  'connection-help': ConnectionHelpPage,
};

const pageName = document.documentElement.dataset.page || 'home';
const Page = pages[pageName];

if (!Page) {
  throw new Error(`未知官网页面：${pageName}`);
}

createApp(Page).mount('#app');

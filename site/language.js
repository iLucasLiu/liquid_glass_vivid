const languageKey = 'vivid-site-language';
const languageButtons = [...document.querySelectorAll('[data-site-lang]')];
const translations = [null, 'aria-label', 'alt', 'content', 'src'].flatMap((attribute) => {
  const key = attribute ? `data-en-${attribute}` : 'data-en';
  return [...document.querySelectorAll(`[${key}]`)].map((element) => ({
    element, attribute,
    zh: attribute ? element.getAttribute(attribute) : element.textContent,
    en: element.getAttribute(key),
  }));
});

function translated(zh, en) {
  return document.documentElement.lang === 'en' ? en : zh;
}

function setSiteLanguage(language) {
  document.documentElement.lang = language;
  for (const {element, attribute, zh, en} of translations) {
    const value = translated(zh, en);
    if (attribute) {
      if (element.getAttribute(attribute) !== value) element.setAttribute(attribute, value);
    } else {
      element.textContent = value;
    }
  }
  for (const button of languageButtons) {
    button.setAttribute('aria-pressed', String(button.dataset.siteLang === language));
  }
  document.dispatchEvent(new Event('vividlanguagechange'));
}

const languageURL = new URL(location.href);
let storedLanguage;
try {
  storedLanguage = localStorage.getItem(languageKey);
} catch {
  // 禁用本地存储时仍可通过当前页面和网址切换语言。
}
const requestedLanguage = languageURL.searchParams.get('lang') ?? storedLanguage;
setSiteLanguage(requestedLanguage === 'en' ? 'en' : 'zh-CN');

for (const button of languageButtons) {
  button.parentElement.hidden = false;
  button.addEventListener('click', () => {
    const language = button.dataset.siteLang;
    if (document.documentElement.lang === language) return;
    setSiteLanguage(language);
    languageURL.searchParams.set('lang', language);
    languageURL.hash = location.hash;
    history.replaceState(null, '', languageURL);
    try {
      localStorage.setItem(languageKey, language);
    } catch {
      // 网址仍保留当前语言。
    }
  });
}

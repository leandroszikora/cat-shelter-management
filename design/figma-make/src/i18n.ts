import i18n from 'i18next'
import {initReactI18next} from 'react-i18next'
import ca from './locales/ca.json'
import es from './locales/es.json'
import en from './locales/en.json'

void i18n.use(initReactI18next).init({
 lng:'ca',
 supportedLngs:['ca','es','en'],
 fallbackLng:{en:['es','ca'],es:['ca'],default:['ca']},
 resources:{ca:{translation:ca},es:{translation:es},en:{translation:en}},
 interpolation:{escapeValue:false},
})

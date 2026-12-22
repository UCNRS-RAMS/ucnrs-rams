import * as Klaro from "klaro/dist/klaro-no-css"
import { setMatomoConsent } from "matomo"

const privacyPolicyUrl = "https://ucnature.org/rams-privacy-statement/"

const setupKlaro = () => {
  const matomoTrackingScript = document.querySelector('[data-name="matomo-tracking"]')

  if (!matomoTrackingScript) {
    return
  }

  const config = {
    htmlTexts: true,
    cookieExpiresAfterDays: 30,
    default: false,
    mustConsent: false,
    acceptAll: true,
    hideLearnMore: true,
    disablePoweredBy: true,
    translations: {
      en: {
        privacyPolicyUrl,
        consentNotice: {
          description:
            // Klaro labels the banner with #id-cookie-title but only renders that element
            // when showNoticeTitle is on, so the heading carries the id instead.
            `<h1 id="id-cookie-title">Cookie Settings</h1>` +
            `<p>RAMS uses cookies that are necessary for the operation of the service and, with your consent, optional analytics cookies.</p>` +
            `<p>RAMS uses Matomo analytics to help us understand how the service is used and to improve its functionality, performance, and user experience. ` +
            `<a href="${privacyPolicyUrl}" target="_blank" rel="noopener">Our Privacy Statement</a> includes more details about the cookies we use and how we protect your privacy.</p>`
        },
        consentModal: {
          title: "Cookie Settings",
          description: "RAMS uses cookies that are necessary for the operation of the service and, with your consent, optional analytics cookies. Use the setting below to choose whether to allow analytics cookies."
        },
        decline: "Allow only necessary cookies",
        ok: "Allow all cookies",
        // Klaro looks up the "Purpose:" label under service.purpose, not at the top level.
        service: {
          purpose: "Purpose"
        },
        purposes: {
          analytics: {
            title: "Analytics"
          }
        }
      }
    },
    services: [
      {
        name: "matomo-tracking",
        default: false,
        translations: {
          zz: {
            title: "Matomo analytics"
          },
          en: {
            description: "RAMS uses Matomo analytics to help us understand how the service is used and to improve its functionality, performance, and user experience. Matomo is hosted by us and does not use a RAMS user identifier."
          }
        },
        purposes: ["analytics"],
        cookies: [[/^_pk_.*$/, "/", window.location.hostname]],
        required: false,
        optOut: false,
        callback: setMatomoConsent
      }
    ]
  }

  window.klaro = Klaro
  window.klaroConfig = config
  Klaro.setup(config)

  document.addEventListener("click", (event) => {
    if (event.target instanceof Element && event.target.closest("[data-klaro-open]")) {
      event.preventDefault()
      Klaro.show()
    }
  })
}

if (document.readyState === "loading") {
  document.addEventListener("DOMContentLoaded", setupKlaro, { once: true })
} else {
  setupKlaro()
}
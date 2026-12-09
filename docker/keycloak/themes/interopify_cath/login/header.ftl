<#-- Interopify brand above the login card, as on the Interopify Surgical sign-in screen.
     The name is the realm's display name, or interopifyBrandName when the realm has none. -->
<#macro content brandName=(realm.displayNameHtml)!''>
  <#assign interopifyBrand = ((realm.displayName)!'')?has_content?then(realm.displayName, msg("interopifyBrandName"))>
  <div id="kc-header-wrapper" class="${properties.kcLoginBrand!} ic-brand">
    <span class="ic-brand-mark" aria-hidden="true">
      <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="1.9"
           stroke-linecap="round" stroke-linejoin="round" focusable="false">
        <path d="M12 20s-7-4.6-7-10a4 4 0 0 1 7-2.5A4 4 0 0 1 19 10c0 5.4-7 10-7 10Z"/>
      </svg>
    </span>
    <span class="ic-brand-text">
      <b>${interopifyBrand}</b>
      <small>${msg("interopifyBrandTagline")}</small>
    </span>
  </div>
</#macro>

<#-- Shown at the bottom of every login card. -->
<#macro content>
  <div class="${properties.kcLoginFooterBand!} ic-footer">
    <p class="${properties.kcLoginFooterBandItem!} ic-footer-note">
      <svg viewBox="0 0 24 24" width="14" height="14" fill="none" stroke="currentColor" stroke-width="1.9"
           stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" focusable="false">
        <path d="M6 11h12v9H6zM8.5 11V8a3.5 3.5 0 0 1 7 0v3"/>
      </svg>
      <span>${msg("interopifyFooterNotice")}</span>
    </p>
  </div>
</#macro>

<#-- Interopify Cath email layout, used by every HTML email (password reset, email verification,
     required actions, organization invites, security event notices, ...).
     Email clients ignore external CSS and SVG, so the layout uses tables and inline styles, and
     the light Surgical palette, which every client renders the same way. -->
<#macro emailLayout>
<!DOCTYPE html>
<html lang="${locale.language}" dir="${(ltr)?then('ltr','rtl')}">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="color-scheme" content="light">
  <meta name="supported-color-schemes" content="light">
  <title>${realmName}</title>
  <style>
    .ic-content p { margin: 0 0 14px; }
    .ic-content p:last-child { margin-bottom: 0; }
    .ic-content a { color: #0a6bcb; font-weight: 600; word-break: break-word; }
    .ic-content ul, .ic-content ol { margin: 0 0 14px; padding-inline-start: 20px; }
  </style>
</head>
<body style="margin:0; padding:0; background-color:#eef2f7;">
  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#eef2f7;">
    <tr>
      <td align="center" style="padding:32px 16px;">
        <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="max-width:560px;">
          <tr>
            <td style="padding:0 4px 16px;">
              <table role="presentation" cellpadding="0" cellspacing="0" border="0">
                <tr>
                  <td width="38" height="38" align="center" valign="middle"
                      style="width:38px; height:38px; border-radius:11px; background-color:#2b6cff; background-image:linear-gradient(140deg,#4cc2ff,#2b6cff); color:#04121f; font:700 20px/38px Arial, sans-serif;">&#9825;</td>
                  <td style="padding-inline-start:12px; font-family:'Segoe UI', system-ui, -apple-system, Arial, sans-serif;">
                    <div style="font-size:16px; font-weight:600; color:#132033; letter-spacing:-0.01em;">${realmName}</div>
                    <div style="font-size:12px; color:#55657a;">${msg("interopifyBrandTagline")}</div>
                  </td>
                </tr>
              </table>
            </td>
          </tr>
          <tr>
            <td class="ic-content"
                style="background-color:#ffffff; border:1px solid #e4eaf2; border-radius:14px; padding:28px; font-family:'Segoe UI', system-ui, -apple-system, Arial, sans-serif; font-size:14px; line-height:1.5; color:#132033;">
              <#nested>
            </td>
          </tr>
          <tr>
            <td style="padding:16px 4px 0; font-family:'Segoe UI', system-ui, -apple-system, Arial, sans-serif; font-size:12px; line-height:1.45; color:#8493a6;">
              ${msg("interopifyEmailFooter")}
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>
</#macro>

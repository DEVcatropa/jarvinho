/// Security topics people ask about, and the English words the sources use for them.
/// A question matching none of these keys is not treated as a security question.
/// Keys are lowercase, without accents, singular. To help another language, add keys here.
const glossary = {
  // Same word in most languages
  'xss': 'cross site scripting xss', 'csrf': 'cross site request forgery csrf', 'ssrf': 'server side request forgery ssrf',
  'sql injection': 'sql injection', 'injection': 'injection', 'jwt': 'json web token jwt', 'oauth2?': 'oauth2 authorization',
  'cors': 'cors', 'csp': 'content security policy csp', 'tls': 'transport layer security tls', 'https': 'transport layer security tls',
  'ssl': 'transport layer security tls', 'hash': 'hash hashing', 'bcrypt': 'bcrypt password storage', 'argon2(id)?': 'argon2id password storage',
  'phishing': 'phishing', 'malware': 'malware', 'ransomware': 'ransomware malware recovery', 'firewall': 'firewall',
  'vpn': 'vpn virtual private network', 'pentest(ing)?': 'penetration testing', 'owasp': 'owasp top 10', 'nist': 'nist framework',
  'mfa': 'multifactor authentication', '2fa': 'multifactor authentication', 'passkey': 'passkey', 'zero trust': 'zero trust architecture',
  'ids': 'intrusion detection', 'ips': 'intrusion prevention', 'siem': 'log management siem', 'ddos': 'denial of service',
  'dos attack': 'denial of service', 'ssh': 'ssh', 'sbom': 'software bill of materials sbom', 'xxe': 'xml external entity',
  'idor': 'insecure direct object reference', 'saml': 'saml', 'prompt injection': 'prompt injection llm', 'clickjacking': 'clickjacking',
  'devsecops': 'secure software development ci cd', 'forense?': 'forensic', 'wi fi': 'wireless wlan', 'wifi': 'wireless wlan',
  // English
  'security': 'security', 'secure': 'secure', 'password': 'password', 'authentication': 'authentication', 'authorization': 'authorization access control',
  'encryption': 'encryption cryptographic', 'encrypt': 'encryption cryptographic', 'cryptography': 'cryptographic', 'vulnerability': 'vulnerability',
  'vulnerabilities': 'vulnerability', 'threat': 'threat', 'attack': 'attack', 'hacker': 'attacker', 'hacked': 'incident response', 'breach': 'breach incident response',
  'incident': 'incident response', 'risk assessment': 'risk assessment', 'forensics?': 'forensic', 'penetration test(ing)?': 'penetration testing',
  'access control': 'access control', 'privacy': 'privacy', 'api key': 'secrets management key', 'secret': 'secrets management', 'backup': 'backup recovery contingency',
  'virus': 'malware antivirus', 'exploit': 'exploit vulnerability', 'digital signature': 'digital signature',
  // Portuguese
  '(guardar|salvar|armazenar) (a |as |uma )?senha': 'password storage hashing',
  'seguranca': 'security', 'seguro': 'secure', 'segura': 'secure', 'senha': 'password', 'autenticacao': 'authentication',
  'autorizacao': 'authorization access control', 'criptografia': 'cryptographic encryption', 'criptografar': 'encryption cryptographic',
  'cifra': 'encryption cipher', 'vulnerabilidade': 'vulnerability', 'falha de seguranca': 'vulnerability', 'ameaca': 'threat',
  'ataque': 'attack', 'invasao': 'intrusion incident response', 'invadido': 'incident response', 'invadida': 'incident response',
  'invadiram': 'incident response', 'hackeado': 'incident response', 'hackearam': 'incident response', 'vazamento': 'breach incident response incidente',
  'vazou': 'breach incident response incidente', 'incidente': 'incident response', 'risco': 'risk assessment', 'analise de risco': 'risk assessment',
  'pericia': 'forensic', 'teste de invasao': 'penetration testing', 'teste de intrusao': 'penetration testing', 'controle de acesso': 'access control',
  'privacidade': 'privacy', 'lgpd': 'lgpd', 'dado pessoal': 'lgpd', 'dados pessoais': 'lgpd', 'dados sensiveis': 'lgpd sensitive data',
  'anpd': 'lgpd', 'chave de api': 'secrets management key', 'segredo': 'secrets management', 'injecao': 'injection', 'injecao de sql': 'sql injection',
  'copia de seguranca': 'backup recovery contingency', 'continuidade': 'contingency planning', 'rede': 'network',
  'log': 'logging log', 'assinatura digital': 'digital signature', 'certificado digital': 'certificate', 'engenharia social': 'social engineering',
  'golpe': 'phishing social engineering', 'negacao de servico': 'denial of service', 'upload de arquivo': 'file upload', 'cookie': 'cookie session',
  'sessao': 'session management', 'autenticacao em dois fatores': 'multifactor authentication', 'dois fatores': 'multifactor authentication',
  'descarte': 'media sanitization', 'apagar dados': 'media sanitization', 'conscientizacao': 'awareness training', 'dependencia': 'vulnerable dependency supply chain',
  'cadeia de suprimentos': 'supply chain', 'nuvem': 'cloud', 'celular': 'mobile device', 'chave criptografica': 'key management',
  'modelagem de ameacas': 'threat modeling', 'validacao de entrada': 'input validation', 'desenvolvimento seguro': 'secure software development',
  // Spanish and French
  'seguridad': 'security', 'contrasena': 'password', 'cifrado': 'encryption', 'vulnerabilidad': 'vulnerability', 'riesgo': 'risk assessment',
  'autenticacion': 'authentication', 'securite': 'security', 'mot de passe': 'password', 'chiffrement': 'encryption', 'attaque': 'attack', 'vulnerabilite': 'vulnerability',
};

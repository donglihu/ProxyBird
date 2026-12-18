import 'package:flutter_test/flutter_test.dart';
import 'package:pointycastle/asymmetric/api.dart';
import 'package:proxypin/network/util/cert/basic_constraints.dart';
import 'package:proxypin/network/util/cert/cert_data.dart';
import 'package:proxypin/network/util/cert/extension.dart';
import 'package:proxypin/network/util/cert/key_usage.dart' as x509;
import 'package:proxypin/network/util/cert/x509.dart';
import 'package:proxypin/network/util/crypto.dart';

const subject = {
  'C': 'CN',
  'ST': 'BJ',
  'L': 'Beijing',
  'O': 'Proxy',
  'OU': 'ProxyBird',
};

X509CertificateData placeholderCA(Map<String, String> s) => X509CertificateData(
      version: 3,
      serialNumber: BigInt.one,
      signatureAlgorithm: '1.2.840.113549.1.1.11',
      issuer: s,
      validity: X509CertificateValidity(
        notBefore: DateTime.now(),
        notAfter: DateTime.now().add(const Duration(days: 365)),
      ),
      subject: s,
      publicKeyData: X509CertificatePublicKeyData(algorithm: 'RSA'),
      subjectAlternativNames: <String>[],
      signature: '',
    );

String issueLeaf(X509CertificateData caRoot, RSAPublicKey pub, RSAPrivateKey caPri, String cn) {
  final s = Map<String, String>.from(subject)..['CN'] = cn;
  return X509Utils.generateSelfSignedCertificate(
    caRoot,
    pub,
    caPri,
    365,
    keyUsage: x509.ExtensionKeyUsage(
        x509.ExtensionKeyUsage.keyCertSign | x509.ExtensionKeyUsage.cRLSign),
    extKeyUsage: [ExtendedKeyUsage.SERVER_AUTH],
    basicConstraints: BasicConstraints(isCA: true),
    sans: [cn],
    serialNumber: '17440',
    subject: s,
  );
}

void main() {
  group('leaf certificate issuing', () {
    test('leaf cert issued for a domain keeps requested CN and SAN', () {
      final caPair = CryptoUtils.generateRSAKeyPair();
      final caPub = caPair.publicKey as RSAPublicKey;
      final caPri = caPair.privateKey as RSAPrivateKey;
      const cn = 'example.com';
      final caMap = Map<String, String>.from(subject)..['CN'] = 'ProxyBird CA';

      final leafPair = CryptoUtils.generateRSAKeyPair();
      final leafPub = leafPair.publicKey as RSAPublicKey;

      final pem = issueLeaf(placeholderCA(caMap), leafPub, caPri, cn);
      final parsed = X509Utils.x509CertificateFromPem(pem);

      // 解析后的 DN 以 OID 为键：2.5.4.3 = CN
      expect(parsed.subject['2.5.4.3'], cn);
      expect(parsed.subjectAlternativNames, contains(cn));
    });

    test('generated leaf cert PEM is well formed', () {
      final caPair = CryptoUtils.generateRSAKeyPair();
      final pri = caPair.privateKey as RSAPrivateKey;
      final leafPub = (CryptoUtils.generateRSAKeyPair().publicKey) as RSAPublicKey;
      final pem = issueLeaf(placeholderCA(subject), leafPub, pri, 'a.test');
      expect(pem, startsWith('-----BEGIN CERTIFICATE-----'));
      expect(pem.trimRight(), endsWith('-----END CERTIFICATE-----'));
    });
  });
}

<img src="https://github.com/guilda-dev/guilda/assets/54563775/20094d9b-22f5-4fb8-aff8-d80dc3cde31b" width="800">

# GUILDA: Grid & Utility Infrastructure Linkage Dynamics Analyzer

A MATLAB power-system simulator for students and researchers in systems and control. Combine blocks into models, then analyse and share them.

[![Open in MATLAB Online](https://www.mathworks.com/images/responsive/global/open-in-matlab-online.svg)](https://matlab.mathworks.com/open/github/v1?repo=guilda-dev/guilda) [![Documentation](https://img.shields.io/badge/Documentation-guilda--doc-0076A8?style=flat)](https://guilda-dev.github.io/guilda-doc/)

## Supported analyses

<table>
<tr>
<td colspan="2" valign="top">
<h3>RMS phasor models</h3>
<p>Three-phase balanced networks in the RMS phasor representation: voltages and currents are complex phasors of their RMS values at the fundamental frequency, the network is a set of algebraic equations, and the dynamics are those of the generators, loads and controllers. Load a standard model, such as the IEEE 9-, 14-, 39- and 68-bus test systems or the IEEJ EAST10, EAST30, WEST10 and WEST30 standard models, or build a network of your own configuration from buses, branches and components.</p>
</td>
</tr>
<tr>
<td valign="top" width="50%">
<h3>Time-domain simulation</h3>
<p>Responses to faults, load and input changes, and initial-value perturbations.</p>
</td>
<td valign="top" width="50%">
<h3>Linear analysis</h3>
<p>Linearize the network around an operating point into <code>Eẋ = Ax + Bu</code>, <code>y = Cx + Du</code>, and analyse small-signal stability from its eigenvalues. The matrices come with the names of the states, inputs and outputs, so they can be used for further linear analyses such as kernel analysis.</p>
</td>
</tr>
<tr>
<td valign="top" width="50%">
<h3>Continuation power flow</h3>
<p>Raise the loads of chosen buses step by step and trace the power-flow solution to draw the nose (PV) curve, then find the maximum loading point to assess voltage stability.</p>
</td>
<td valign="top" width="50%">
<h3>Optimal power flow</h3>
<p>General formulations of OPF problems on the same network.</p>
</td>
</tr>
<tr>
<td valign="top" width="50%">
<h3>Controller design from scripts</h3>
<p>Design controllers in MATLAB scripts, for example an LQR gain from the linear model, attach them as local or global controllers, then simulate or linearize the network to evaluate them.</p>
</td>
<td valign="top" width="50%">
<h3>Graph &amp; animation</h3>
<p>Network graphs whose node heights and colours follow the response.</p>
</td>
</tr>
</table>

## License

GUILDA is released under the MIT License. See the [`LICENSE`](./LICENSE) file.

## Developers

GUILDA is developed by the [Ishizaki Laboratory](https://lim.ishizaki-lab.jp), Institute of Science Tokyo. It continues power_simulator, developed by Takahiro Kawaguchi (Gunma University).

## Books and articles

- T. Ishizaki, T. Kawaguchi and K. Kawabe, [「電力系統のシステム制御工学 – システム数理と MATLAB シミュレーション –」](https://lim.ishizaki-lab.jp/guilda#h.66rvn04iyvio), Corona Publishing (in Japanese). The textbook explains power systems in the language of systems and control and uses GUILDA for its numerical examples.
- T. Nishino, T. Kawaguchi and T. Ishizaki, [「GUILDA：エネルギーナレッジマネジメントのはじめの一歩」](https://www.jstage.jst.go.jp/article/sicejl/62/9/62_559/_article/-char/ja), *計測と制御*, Vol. 62, No. 9, pp. 559–563, 2023 (in Japanese).
- [Introductory article](https://www.jstage.jst.go.jp/article/sicejl/62/10/62_640/_pdf/-char/ja), *計測と制御*, Vol. 62, No. 10 (in Japanese, PDF).

## How to cite

To cite GUILDA in published work, give the GitHub repository with the version or commit you used and the date you accessed it, for example:

```
GUILDA: Grid & Utility Infrastructure Linkage Dynamics Analyzer, https://github.com/guilda-dev/guilda (version/commit, accessed YYYY-MM-DD).
```

## Third-party software

GUILDA itself is licensed under the [MIT License](./LICENSE).
The documentation site bundles [KaTeX](https://katex.org) to render math, unchanged, under its own licenses
(KaTeX: MIT License; KaTeX fonts: SIL Open Font License 1.1).
See [`_GUILDAdoc/vendor/README.md`](./_GUILDAdoc/vendor/README.md) for versions, sources, copyright holders and license files.

//import admin from "../config/firebase.js";
import User from "../models/user.js";
import { sendResetPasswordEmail, sendVerificationEmail } from "../utils/emailService.js";
import { generateToken, generateRefreshToken, setRefreshCookie, hashToken } from "../utils/generateToken.js";
import crypto from 'crypto'
import { PUBLIC_USER_FIELDS } from "../utils/userProjections.js";
import { generateVerificationCode, hashVerificationCode } from "../helpers/accountVerification.js";



const REFRESH_GRACE_MS = 20 * 1000; // 20 segundos
export const TERMS_VERSION = 'v1';

export const validateEmail = async(req, res) =>{
    try {

        const {email} = req.query;

        if(!email){
                return res.status(400).json({
                ok: false,
                message: "Please enter an email"
            })
        }

        const exists = await User.findOne({email});


        return res.status(200).json({
            ok: true,
            available: !exists
        })
        
    } catch (error) {
        console.log(error)
        return res.status(500).json({
            ok: false,
            message: "Internal error on email validation"
        })
    }
}

export const register = async (req, res) => {
    try {
        const { name, lastname, email, password, phone, ntrplvl, gender, country, termsAndConditions, termsVersion } = req.body;

        if (!password || typeof password !== 'string' || password.length < 6) {
            return res.status(400).json({
                ok: false,
                message: "Valid password is required (min 6 characters)"
            });
        }

        const exists = await User.findOne({ email });

        if (exists) {
            return res.status(409).json({ ok: false, message: 'Email already registered' });
        }

        if (termsAndConditions !== true || (termsVersion !== undefined && termsVersion !== TERMS_VERSION)) {
            return res.status(400).json({
                ok: false,
                message: 'Terms and conditions have not been accepted'
            });
        }

        const termsAcceptedAt = new Date();

        const user = await User.create({
            name,
            lastname,
            email,
            password,
            phone,
            ntrplvl,
            gender,
            country,
            termsAndConditions: true,
            termsVersion: TERMS_VERSION,
            termsAcceptedAt,
            termsAcceptanceHistory: [{
                version: TERMS_VERSION,
                acceptedAt: termsAcceptedAt,
                userAgent: (req.headers['user-agent'] || '').slice(0, 300)
            }]
        });

        const accessToken = generateToken(user);

        const rawRefresh = generateRefreshToken();
        const refreshExpires = new Date(Date.now() + 30 * 24 * 60 * 60 * 1000);

       user.sessions = [{
            refreshTokenHash: hashToken(rawRefresh),
            expiresAt: refreshExpires,
            userAgent: req.headers["user-agent"]
        }];

        // --- verificación de cuenta ---
        const code = generateVerificationCode();
        user.verificationCodeHash = hashVerificationCode(code);
        user.verificationCodeExpires = new Date(Date.now() + 15 * 60 * 1000);
        user.lastVerificationSentAt = new Date();

        await user.save();

        setRefreshCookie(res, rawRefresh, refreshExpires);

        // no bloqueamos el registro si falla el mail, solo logueamos
        sendVerificationEmail(user.email, user.name, code).catch(err => console.log(err));

        const safeUser = await User.findById(user._id).select(PUBLIC_USER_FIELDS);

        res.status(201).json({
            ok: true,
            accessToken,
            user: safeUser
        });

    } catch (error) {
        console.log(error);
        res.status(500).json({
            ok: false,
            message: 'Internal server error on registration'
        });
    }
};

export const login = async (req, res) => {
    try {
        const { email, password } = req.body;

        const user = await User.findOne({ email })
            .select('+password +sessions -resetPasswordToken -resetPasswordExpire');

        if (!user) {
            return res.status(401).json({ ok: false, message: "Invalid credentials" });
        }

        if (user.isActive === false) {
            return res.status(400).json({ ok: false, message: 'This account is inactive' });
        }

        if (user.provider === 'google') {
            return res.status(400).json({
                ok: false,
                message: "User registered with external provider (Google, Facebook, X)"
            });
        }

        if (user.lockUntil && user.lockUntil > Date.now()) {
            return res.status(401).json({
                ok: false,
                message: "Account is locked due to multiple login failed attempts"
            });
        }

        if (!user.password) {
            console.error(`Local user ${user.email} has no password stored`);
            return res.status(401).json({ ok: false, message: "Invalid credentials" });
        }

        const isMatch = await user.comparePassword(password);

        if (!isMatch) {
            user.loginAttempts += 1;

            if (user.loginAttempts >= 5) {
                user.lockUntil = Date.now() + (30 * 60 * 1000);
            }

            await user.save();

            return res.status(401).json({ ok: false, message: "Invalid credentials" });
        }

        user.loginAttempts = 0;
        user.lockUntil = null;
        user.successfulLoginCount = (user.successfulLoginCount || 0) + 1;

        const accessToken = generateToken(user);

        const rawRefresh = generateRefreshToken();
        const refreshExpires = new Date(Date.now() + 30 * 24 * 60 * 60 * 1000);

        // limpia sesiones caducadas antes de añadir la nueva
        user.sessions = (user.sessions || []).filter(s => s.expiresAt > new Date());

        user.sessions.push({
            refreshTokenHash: hashToken(rawRefresh),
            expiresAt: refreshExpires,
            userAgent: req.headers["user-agent"]
        });

        await user.save();

        setRefreshCookie(res, rawRefresh, refreshExpires);

        const safeUser = await User.findById(user._id).select(PUBLIC_USER_FIELDS);

        return res.json({ ok: true, accessToken, user: safeUser });

    } catch (error) {
        console.log(error);
        res.status(500).json({ ok: false, message: 'Internal login server error' });
    }
};

// 🔧 FIX (logout bug — causa raíz nº2, además del trust proxy en server.js):
//
// La versión anterior hacía find() + mutar el array en memoria + save().
// Si dos peticiones de refresh llegaban casi a la vez con el MISMO refresh
// token (dos pestañas del navegador, un reintento de red, o el propio
// frontend disparando dos refrescos en paralelo — ver el fix aplicado en
// axios.js / AuthContext.jsx), ambas pasaban la validación igual de bien, y
// el segundo `save()` podía pisar silenciosamente al primero: no había
// ninguna comprobación atómica de "el hash antiguo sigue siendo el actual".
//
// Resultado: la cookie que se queda en el navegador (la de la petición que
// "pierde" la carrera en el servidor, pero cuya respuesta llega después) ya
// no coincide con el hash guardado en la base de datos. El siguiente
// refresh devuelve "Invalid session" aunque el refresh token de 30 días
// siguiera siendo perfectamente válido — la app te expulsa a /login sin que
// haya pasado nada raro.
//
// La solución tiene dos partes:
//   1. Rotar con `findOneAndUpdate` (compara-y-cambia atómico sobre el hash
//      actual) en vez de find + mutar + save.
//   2. Guardar el hash recién rotado ("previousRefreshTokenHash") con una
//      ventana de gracia corta (20s). Si llega una petición duplicada o
//      tardía usando ese hash ya rotado pero DENTRO de la ventana de gracia,
//      se le entrega un access token válido sin tocar la cookie (la cookie
//      correcta ya la dejó la petición que ganó la rotación, en el mismo
//      navegador) en vez de invalidar toda la sesión del usuario.
//
// Fuera de la ventana de gracia, el comportamiento de seguridad es
// exactamente el mismo que antes: un hash que no es ni el actual ni el
// recién rotado devuelve 401 "Invalid session".

export const refresh = async (req, res) => {
    try {
        const rawRefresh = req.cookies.refreshToken;
        if (!rawRefresh) {
            return res.status(401).json({ ok: false, message: "No refresh token" });
        }

        const hash = hashToken(rawRefresh);

        const newRawRefresh = generateRefreshToken();
        const newHash = hashToken(newRawRefresh);
        const newExpires = new Date(Date.now() + 30 * 24 * 60 * 60 * 1000);
        const graceUntil = new Date(Date.now() + REFRESH_GRACE_MS);

        // Rotación atómica: solo hay match (y por tanto éxito) si ese hash
        // sigue siendo el hash ACTUAL de la sesión en este instante exacto.
        const rotatedUser = await User.findOneAndUpdate(
            { "sessions.refreshTokenHash": hash },
            {
                $set: {
                    "sessions.$.refreshTokenHash": newHash,
                    "sessions.$.expiresAt": newExpires,
                    "sessions.$.previousRefreshTokenHash": hash,
                    "sessions.$.previousHashGraceUntil": graceUntil
                }
            },
            { new: true }
        ).select("+sessions");

        if (rotatedUser) {
            if (rotatedUser.isActive === false) {
                return res.status(401).json({ ok: false, message: "Invalid session" });
            }

            setRefreshCookie(res, newRawRefresh, newExpires);

            const accessToken = generateToken(rotatedUser);
            return res.json({ ok: true, accessToken });
        }

        // No se encontró como hash ACTUAL. Antes de rechazar, comprobamos si
        // es el hash que se acaba de rotar (petición duplicada o tardía
        // dentro de la ventana de gracia).
        const graceUser = await User.findOne({
            "sessions.previousRefreshTokenHash": hash,
            "sessions.previousHashGraceUntil": { $gt: new Date() }
        }).select("+sessions");

        if (!graceUser || graceUser.isActive === false) {
            return res.status(401).json({ ok: false, message: "Invalid session" });
        }

        // No reemitimos cookie aquí: la petición que ganó la rotación ya dejó
        // la cookie correcta en el navegador (misma pestaña/perfil, mismo
        // origen). Solo entregamos un access token válido para que esta
        // petición duplicada no acabe invalidando la sesión del usuario.
        const accessToken = generateToken(graceUser);
        return res.json({ ok: true, accessToken });

    } catch (error) {
        console.log(error);
        res.status(500).json({ ok: false, message: 'Internal refresh server error' });
    }
};

export const verifyAccount = async(req, res) => {
    try {
        const userId = req.user._id

        const {code} = req.body;

        if(!code || typeof code !== 'string'){
            return res.status(400).json({
                ok: false,
                message: 'Verification code is required'
            })
        }

        const user = await User.findById(userId).select('+verificationCodeHash +verificationCodeExpires +verificationAttempts')

        if(!user){
            return res.status(400).json({
                ok: false,
                message: 'User not found'
            })
        }

         if(user.isVerified){
            return res.status(400).json({
                ok: false,
                message: 'Your account is already verified'
            })
        }

         if(!user.verificationCodeHash || !user.verificationCodeExpires){
            return res.status(400).json({
                ok: false,
                message: 'No verification code. Please provide a new one'
            })
        }

         if(user.verificationCodeExpires < new Date()){
            return res.status(400).json({
                ok: false,
                message: 'Verification code has expired'
            })
        }

        if(user.verificationAttempts >= 5){
            return res.status(400).json({
                ok: false,
                message: 'Too many attempts please request new code'
            })
        }

        const isMatch = user.verificationCodeHash === hashVerificationCode(code)

        if(!isMatch){
            user.verificationAttempts += 1;
            await user.save();
            return res.status(400).json({
                ok: false,
                message: 'Invalid verification code'
            })
        }

        user.isVerified = true;
        user.verificationCodeHash = null;
        user.verificationCodeExpires = null;
        user.verificationAttempts = 0

        await user.save();

        return res.status(200).json({
            ok: true,
            message: 'Account has been correctly verified'
        })
        
    } catch (error) {
        console.log(error)
        return res.status(500).json({
            ok: false,
            message: 'Internal server error with account verification'
        })
    }
}

export const resendVerification = async(req, res) =>{
    try {
         const userId = req.user._id

        const user = await User.findById(userId).select('+lastVerificationSentAt')

        if(!user){
            return res.status(400).json({
                ok: false,
                message: 'User not found'
            })
        }

        if(user.isVerified){
            return res.status(400).json({
                ok: false,
                message: 'User already verified'
            })
        }
        
         if (user.lastVerificationSentAt && (Date.now() - user.lastVerificationSentAt.getTime()) < 60 * 1000) {
            return res.status(429).json({
                ok: false,
                message: "Please wait a moment before requesting a new code" 
            });
        }

        const code = generateVerificationCode();
        user.verificationCodeHash = hashVerificationCode(code);
        user.verificationCodeExpires = new Date(Date.now() + 15 * 60 * 1000);
        user.verificationAttempts = 0;
        user.lastVerificationSentAt = new Date();

        await user.save();

        sendVerificationEmail(user.email, user.name, code)
            .catch(err => console.log(err))


        return res.status(200).json({
            ok: true,
            message: 'Verification code sent'
        })



        
    } catch (error) {
        console.log(error)
        return res.status(500).json({
            ok: false,
            message: 'Internal server error resending code'
        })
    }
}

// cierra solo el dispositivo actual
export const logout = async (req, res) => {
    const rawRefresh = req.cookies.refreshToken;
    if (rawRefresh) {
        const hash = hashToken(rawRefresh);
        await User.updateOne(
            { "sessions.refreshTokenHash": hash },
            { $pull: { sessions: { refreshTokenHash: hash } } }
        );
    }
    res.clearCookie("refreshToken", { path: "/api/user" });
    res.json({ ok: true });
};

// cierra sesión en todos los dispositivos (requiere req.user del middleware protect)
export const logoutAllDevices = async (req, res) => {
    await User.updateOne({ _id: req.user._id }, { $set: { sessions: [] } });
    res.clearCookie("refreshToken", { path: "/api/user" });
    res.json({ ok: true });
};

// export const googleAuth = async(req, res) =>{
//     try {
        
//         const {token} = req.body;

//         if(!token) return res.status(400).json({
//             ok: false,
//             message: "Token missing"
//         })

//         const decoded = await admin.auth().verifyIdToken(token);

//         const {uid, email, name} = decoded;

//         let user = await User.findOne({email});

//         if(!user){
//                 const [first, ...last] = (name || "User").split(" ")

//                 user = await User.create({
//                     name: first,
//                     lastname: last.join(" "),
//                     email,
//                     provider: "google",
//                     firebaseUid: uid
//                 })
//         }

//         const isProfileComplete = !!user.phone && !!user.ntrplvl && !!user.phone && !!user.country

//             res.json({
//                 token: generateToken(user),
//                 user: {
//                     id: user._id,
//                     email: user.email,
//                     role: user.role,
//                     name: user.name,
//                     isProfileComplete
//                 }
//         })
        
//     } catch (error) {
//         console.log(error)
//         res.status(500).json({
//             ok: false,
//             error: 'Internal google registery server error'
//         })
//     }
// }

export const viewAllUsers = async(req, res) =>{
    try {
        const users = await User.find({isDeleted: {$ne: true}})
            .select('-resetPasswordToken -resetPasswordExpire');
        res.status(200).json(users)
    } catch (error) {
        console.log(error)
        res.status(500).json({
            ok: false,
            error: 'Internal error fetching users'
        })
    }
}

export const viewUser = async(req, res) =>{  
    try {
        const {id} =  req.params;

        const user = await User.findById(id)

        if(!user){
            return res.status(400).json({
                ok: false,
                message: 'User not found'
            })
        }

        return res.status(200).json(user)


    } catch (error) {
        console.log(error)
        res.status(500).json({
            ok: false,
            error: 'Internal error fetching user'
        })
    }
}

export const resetPasswordEmail = async (req, res) => {
    try {
        const { email } = req.body;

        if (!email || typeof email !== 'string') {
            return res.status(400).json({ ok: false, message: "Email is required" });
        }

        const user = await User.findOne({ email: email.toLowerCase().trim() });

        if (!user || user.provider !== 'local') {
            return res.status(400).json({
                ok: false,
                message: "User not found or email provider is not local"
            });
        }

        const resetToken = crypto.randomBytes(32).toString("hex");

        user.resetPasswordToken = crypto.createHash("sha256").update(resetToken).digest("hex");
        user.resetPasswordExpire = new Date(Date.now() + 15 * 60 * 1000);

        await user.save();

        const resetUrl = `${process.env.FRONTEND_URL}/reset-password/${resetToken}`;

        await sendResetPasswordEmail(user.email, resetUrl);

        return res.status(200).json({ ok: true, message: 'Reset password email sent' });

    } catch (error) {
        console.log(error);
        return res.status(500).json({
            ok: false,
            message: 'Internal server error, cannot reset password'
        });
    }
};

export const resetPassword = async (req, res) => {
    try {
        const { password } = req.body;   // ✅ destructurar el campo

        if (!password || typeof password !== 'string' || password.trim().length === 0) {
            return res.status(400).json({
                ok: false,
                message: "Password is required"
            });
        }

        const hashedToken = crypto.createHash("sha256").update(req.params.token).digest("hex");

        const user = await User.findOne({
            resetPasswordToken: hashedToken,
            resetPasswordExpire: { $gt: Date.now() }
        }).select('+password');

        if (!user) {
            return res.status(400).json({
                ok: false,
                message: "Invalid or expired token"
            });
        }

        // new pass
        user.password = password;

        // clean tokens
        user.resetPasswordToken = null;
        user.resetPasswordExpire = null;

        await user.save();

        return res.status(200).json({
            ok: true,
            message: "Password reset successfully"
        });

    } catch (error) {
        console.log(error);
        return res.status(500).json({
            ok: false,
            message: "Internal error reseting password"
        });
    }
};


export const completeProfile = async (req, res) => {
  try {

    const { phone, gender, ntrplvl, country } = req.body;

    const user = await User.findByIdAndUpdate(
        req.user.id,
        { phone, gender, ntrplvl, country },
        { new: true }
    );

    res.status(200).json(user)
    
  } catch (error) {
    console.log(error)
    return res.status(500).json({
        ok: false,
        message: 'Internal error completing profile'
    })
  }
};

export const completeOnboarding = async(req, res) =>{
    try {

        const userId = req.user._id

        const user = await User.findByIdAndUpdate(
            userId,
            {isFirstLogin: false},
            {new: true}            
        ).select("-password");

        if(!user) return res.status(500).json({
            ok: false,
            message: "User not found"
        })

        return res.status(200).json({
            message: "Onboarding complete",
            isFirstLogin: user.isFirstLogin
        })
        
    } catch (error) {
        console.log(error)
        return res.status(500).json({
            ok: false,
            message: "Internal error completing onboarding"
        })
    }
}

export const getMeAuth = async (req, res) => {
    try {
        return res.status(200).json({
            ok: true,
            user: req.user,
            termsUpdateRequired: req.user.termsVersion !== TERMS_VERSION,
            currentTermsVersion: TERMS_VERSION

        });
    } catch (error) {
        console.log(error);
        return res.status(500).json({
            ok: false,
            message: "Server error obtaining user"
        });
    }
};

export const adminNote = async(req, res) =>{
    const {id} = req.params;
    const {note, kind, category} = req.body;
    const {role} = req.user;

    try {

        if(role !== 'admin') return res.satus(403).json({
            oK: false,
            message: 'You are not authorized to access this resource'
        });

        const user = await User.findById(id);

        if(!user) return res.status(400).json({
            ok: false,
            message: 'User not found'
        })

        const isWarning = kind === 'warning'

        user.notesHistory.push({
            note,
            kind: isWarning ? 'warning' : 'note',
            category: isWarning ? category : null,
            createdBy: req.user._id
        });

        await user.save();

        res.status(200).json({
            message: isWarning ? 'Warning added successfully' : 'Note added sucessfully',
            notesHistory: user.notesHistory
        })

        
    } catch (error) {
        return res.satus(500).json({
            oK: false,
            message: 'Internal error adding note'
        })
    }
}

export const userNotes = async(req, res) =>{
    try {

        const {id} = req.params;

        const userNotes = await User.findById(id).select('notesHistory').populate('notesHistory.createdBy', 'name lastname')

        if(!userNotes){
                res.status(400).json({
                ok: false,
                message: 'User notes not found'
            })
        }
        res.status(200).json(userNotes)
        
    } catch (error) {
        console.log(error)
        res.status(500).json({
            ok: false,
            message: 'Server error obtaining notes'
        })
    }
}

export const suspendUser = async(req, res) =>{
    try {

        const {id} = req.params;

        const {note, days , category} = req.body;

        const user = await User.findById(id);

        if(!user){
            return res.status(404).json({
                ok: false,
                message: "User not found"
            })
        }

        user.suspendedUntil = new Date(Date.now() + days * 24 * 60 * 60 * 1000)

        user.suspendedBy = req.user._id;
        user.suspensionCategory = category;
        user.suspensionNote = note

        user.notesHistory.push({
            note,
            kind: 'suspension',
            category,
            days,
            createdBy: req.user._id
        });

        await user.save();

        return res.status(200).json({
            ok: true,
            message: `User suspended for ${days} day(s).`,
            suspendedUntil: user.suspendedUntil
        })        
        
    } catch (error) {
        console.log(error)
        res.status(500).json({
            ok: false,
            message: 'Unable to suspend user'
        })
    }
}

export const acceptTerms = async(req, res) =>  {
    try {

        const {accept} = req.body;

        if(accept !== true){
            return res.status(400).json({
                ok: false,
                message: 'You must accept Terms and Conditions to continue'
            })
        }

        const now = new Date();

        const user = await User.findOneAndUpdate(
            {_id: req.user._id, termsVersion: {$ne: TERMS_VERSION}},
            {
                $set:{
                    termsAndConditions: true,
                    termsVersion: TERMS_VERSION,
                    termsAcceptedAt: now
                },
                $push:{
                    termsAcceptanceHistory:{
                        $each: [{
                            version: TERMS_VERSION,
                            acceptedAt: now,
                            userAgent: (req.headers['user-agent'] || '').slice(0, 300)
                        }],
                        $slice: -20
                    }
                }
            },
            {new: true}
        ).select('termsVersion termsAcceptedAt');

        if(!user){
            return res.status(200).json({
                ok: false,
                message: 'Terms and Conditions already accepted',
                termsVersion: TERMS_VERSION
            })
        }

        return res.status(200).json({
            ok: true,
            message: 'Terms and conditions accepted',
            termsVersion: user.termsVersion,
            termsAcceptedAt: user.termsAcceptedAt
        })
        
    } catch (error) {
        console.log(error)
        res.status(500).json({
            ok: false,
            message: 'Error accepting new terms and conditions'
        })
    }
}

export const termStats = async(req,res) =>{
    try {

        const activeFilter = {isActive: true, isDeleted: {$ne: true}}

        const [totalUsers, accepted] = await Promise.all([
            User.countDocuments(activeFilter),
            User.countDocuments({...activeFilter, termsVersion: TERMS_VERSION})
        ]);

        return res.status(200).json({
            ok: true,
            currentVersion: TERMS_VERSION,
            totalUsers,
            accepted,
            pending: totalUsers - accepted
        })
        
    } catch (error) {
        console.log(error)
        res.status(500).json({
            ok: false,
            message: 'Internal error obtaining Terms and Conditions stats'
        })
    }
}